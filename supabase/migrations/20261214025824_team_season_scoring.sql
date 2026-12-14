-- Meet or game, decided once (BP app codebase-health-4 ticket 10). The morning job's MEETS
-- (sources/scripts/team_seasons.py) writes each high school season's `scoring`; team_season sends it, and the
-- Team page reads it in place of its own sport-name lists:
--   null       a game sport: Next game, the record card's Overall.
--   'points'   a meet sport scored in team points: "563 pts" (swim, cross country, track, skiing).
--   'strokes'  golf: a bare total, the lowest wins, so no best.
--   'score'    gymnastics: a bare score with decimals, the record card's Best score.
-- Before this the meet check was "the season read has a dual or a meet", so a meet team before its first meet
-- read as a game team. The function is 20261209180500_team_season_meets_only_meet_sports.sql with two changes:
-- `scoring` goes out, and `meets` (and the season's no-duals rule) follow it in place of the games' kinds.
--
-- Roll back: re-run 20261209180500_team_season_meets_only_meet_sports.sql, then
--   alter table public.team_seasons drop column scoring;

alter table public.team_seasons add column scoring text check (scoring in ('points', 'strokes', 'score'));
comment on column public.team_seasons.scoring is
  'How a meet sport is scored, from team_seasons.py MEETS: points, strokes or score; null for a game sport.';

-- One time: the seasons already read. Today every season with a dual or a meet is a meet sport, gymnastics the
-- only one scored bare (no golf season is read yet); the morning job writes it from here on.
update public.team_seasons s
set scoring = case when a.name ilike '%gymnast%' then 'score' else 'points' end
from public.team_activities a
where a.id = s.activity_id and exists (select 1 from jsonb_array_elements(s.games) x where x ? 'kind');

create or replace function public.team_season(p_activity uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with a as (
    select a.*, coalesce(a.fielded_by, a.team_id) as owner,
           coalesce(private.sport_gender(a.name),
                    case a.team_id when 'saint-johns' then 'boys' when 'saint-benedict' then 'girls' end) as gender
    from public.team_activities a where a.id = p_activity
  ),
  t as (select t.* from public.teams t join a on t.id = a.team_id),
  s as (select s.* from public.team_seasons s join a on s.activity_id = a.id order by s.read_at desc limit 1),
  -- The activity's own games in the app, its co-op's included (a JV or a C-squad's "Basketball · JV" aside).
  g as (
    select e.id, e.event_date, e.start_time, e.occasion, e.final_score, e.team_ids,
           coalesce(array_position(e.team_ids, a.owner), array_position(e.team_ids, a.coop)) as side,
           (select k from unnest(e.team_ids) k
            where k is distinct from a.owner and k is distinct from a.coop limit 1) as other_id
    from a join public.team_activities ta on ta.id = a.id
    join public.club_events e on public.activity_has_event(ta, e)
    where e.status = 'approved' and e.cancelled_at is null and cardinality(e.team_ids) = 2
      and (a.owner = any(e.team_ids) or a.coop = any(e.team_ids)) and coalesce(e.sport, '') not like '%·%'
  ),
  last_read as (select max((x ->> 'date')::date) as d from s, jsonb_array_elements(s.games) x),
  -- A meet sport's games carry a kind (team-pages 04): a dual ("dual", decimals kept) or a meet of many teams
  -- ("meet", its place). They go out apart, as `meets`, so a build before 04 never meets a decimal or a place.
  tagged as (select x from s, jsonb_array_elements(s.games) x where x ? 'kind'),
  -- Our finals that count: every one when no season was read; past the last game read for a live college.
  ours as (
    select g.*, g.final_score[g.side] as us, g.final_score[3 - g.side] as them
    from g
    where g.final_score is not null and cardinality(g.final_score) = 2
      and ((not exists (select 1 from s)
            -- This season only: from August 1 of the school year (a fall, winter or spring team alike).
            and g.event_date >= make_date(extract(year from (now() at time zone 'America/Chicago')::date
                                                  - interval '7 months')::int, 8, 1))
           or ((select live from s) and g.event_date > coalesce((select d from last_read), '1900-01-01')))
  ),
  results as (
    select (x ->> 'date')::date as d, x ->> 'opponent' as other_name, x ->> 'team_id' as other_id,
           (x ->> 'home')::boolean as home, (x ->> 'us')::int as us, (x ->> 'them')::int as them,
           x ->> 'round' as round
    from s, jsonb_array_elements(s.games) x
    where not x ? 'kind'
    union all
    select o.event_date, null, o.other_id, o.side = 1, o.us, o.them, o.occasion from ours o
  ),
  photos as (
    select distinct on (p.url) p.url, p.credit, p.kind, p.added_at
    from public.place_photos p, t, a
    where p.status = 'live'
      and ((p.kind = 'action' and p.entry_id = 'team-' || t.id
            and private.event_subject(null, a.name, null) = any(p.subjects))
        or (p.kind = 'scene' and p.entry_id = any(t.photo_entries)
            and private.event_subject(null, a.name, null) = any(p.subjects))
        or (p.kind = 'event' and p.event_id in (select g.id from g)))
      and (a.gender is null or not (p.subjects && array['boys', 'girls']) or a.gender = any(p.subjects))
  )
  select jsonb_build_object(
    'activity', jsonb_build_object('id', a.id, 'name', a.name),
    'team', jsonb_build_object('id', t.uuid, 'slug', t.id, 'name', coalesce(t.school_name, t.name),
                               'short', t.short_name, 'logo', t.logo_url, 'colors', t.colors),
    'photos', (select coalesce(jsonb_agg(jsonb_build_object('url', x.url, 'credit', x.credit)
                                         order by x.kind = 'action' desc, x.added_at desc), '[]')
               from (select * from photos order by kind = 'action' desc, added_at desc limit 8) x),
    'season', (select jsonb_build_object(
                 'season', s.season,
                 'wins', s.wins + (select count(*) from ours where us > them),
                 'losses', s.losses + (select count(*) from ours where us < them),
                 'ties', s.ties + (select count(*) from ours where us = them),
                 'conf', s.conf_name, 'conf_wins', s.conf_wins, 'conf_losses', s.conf_losses, 'conf_ties', s.conf_ties,
                 'points_for', (select sum(us) from results), 'points_against', (select sum(them) from results),
                 'source', s.source_url)
               from s
               -- A meet team with no duals has no record: a build before 04 shows "No games yet", not 0-0.
               where s.wins + s.losses + s.ties + (select count(*) from ours) > 0 or s.scoring is null),
    'scoring', (select s.scoring from s),
    -- A meet sport always sends its list, empty before its first meet, so a build before ticket 10 still says
    -- "Next meet"; a game sport sends none.
    'meets', (select coalesce((select jsonb_agg(m.x || jsonb_build_object('logo', o.logo_url,
                                                                         'other', coalesce(o.short_name, m.x ->> 'opponent'))
                                                order by m.x ->> 'date' desc)
                               from tagged m left join public.teams o on o.id = m.x ->> 'team_id'), '[]')
              from s where s.scoring is not null),
    'next', (select jsonb_build_object('id', g.id, 'date', g.event_date, 'time', g.start_time,
                                       'occasion', g.occasion, 'home', g.side = 1,
                                       'other', jsonb_build_object('name', coalesce(o.short_name, o.name, g.other_id),
                                                                   'logo', o.logo_url),
                                       'card', (select ec.card from private.event_cards(array[g.id]) ec))
             from g left join public.teams o on o.id = g.other_id
             where g.final_score is null and g.event_date >= (now() at time zone 'America/Chicago')::date
             order by g.event_date, g.start_time limit 1),
    'results', (select coalesce(jsonb_agg(jsonb_build_object(
                    'date', r.d, 'other', coalesce(o.short_name, r.other_name, o.name, r.other_id),
                    'logo', o.logo_url, 'home', r.home, 'us', r.us, 'them', r.them, 'round', r.round)
                  order by r.d desc), '[]')
                from results r left join public.teams o on o.id = r.other_id),
    'tabs', coalesce((select s.tabs from s), '[]'),
    'players', (select coalesce(jsonb_agg(jsonb_build_object('uni', p.uni, 'name', p.name, 'pos', p.pos,
                                                             'stats', p.stats) order by p.name), '[]')
                from public.player_season_stats p, s
                where p.activity_id = a.id and p.season = s.season and not p.hidden))
  from a, t
$$;
revoke execute on function public.team_season(uuid) from public;
grant execute on function public.team_season(uuid) to anon, authenticated;
