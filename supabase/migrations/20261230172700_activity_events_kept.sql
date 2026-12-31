-- Each activity's Events are worked out once and kept (BP app docs/plans/fast-reads, ticket 01; Jesse's yes
-- 2026-12-30). A Team page's season read 2.2 s on the live database: `team_season` asked activity_has_event about
-- every Event in the Town (4,023) to keep one team's 21, about 0.35 ms each, and no index can answer it. The answer
-- changes only when an Event or an activity changes, so it is kept in a table and every read looks it up.
--
-- Adds only: one table, four functions (two of them the triggers'), five triggers, and a new body for team_season.
-- Nothing a neighbour sees changes.
--
--   private.activity_events           one row for each activity and each Event that belongs to it, whatever the
--                                     Event's status: a read keeps its own rules for approved, called off, level
--                                     and who may see it. Found by activity (its key) and by Event (its index).
--                                     An Event or an activity that is deleted takes its rows with it.
--   private.activity_events_checked   what activity_has_event says, asked only of likely pairs: an Event that names
--                                     the activity's team (its own, the team that fields it, its co-op) and passes
--                                     private.activity_may_have, as the reads before this did (school-search 06,
--                                     town-feed 67, launch-ready 37). activity_has_event stays the one truth.
--   private.activity_events_keep      makes the table say what the check says, for some activities, some Events, or
--                                     with neither for all of them. Nothing else writes the table.
--
-- Kept right at the moment of change:
--   - an Event added, or changed in one of the five fields the check reads (sport, activity_name, team_ids,
--     activity_team, meet_teams): that Event's pairs. A change to any other field (a score, a photo, a time) runs
--     nothing.
--   - an activity added, deleted or changed (team_id, name, fielded_by, coop, sort, and its stored sport_base and
--     sport_gender): every activity of the teams the row names, since the check looks at an activity's sisters. Once
--     a statement, not once a row. The two stored columns change with no other field when a migration remakes
--     private.sport_base or sport_gender and refreshes the rows (`update public.team_activities set name = name`,
--     school-feed 06): the check and the fill read them, so that refresh works those teams' pairs out again.
-- What no trigger sees: a migration that remakes activity_has_event or one of its helpers changes the answer with no
-- row changed, so it also runs `select private.activity_events_keep();` (tests/activity_events.test.mjs checks every
-- migration after this one), after the refresh when it has one. An activity changed in the same instant an Event is
-- added can miss that one pair; the nightly Promise (fast-reads 02) lists it, and
-- `select private.activity_events_keep();` puts it right (supabase/README.md, "Which Events are an activity's").
--
-- The first fill is the last statement here. The stories load migrations on empty tables, so on the live database
-- read `select count(*) from private.activity_events` after applying (fast-reads 09).
--
-- Roll back: team_season's body from 20261220054748_team_season_meet_schedule.sql; the table and its triggers can
-- stay unused, or: drop table private.activity_events cascade; drop function private.activity_events_keep,
-- private.activity_events_checked, private.activity_events_of_event, private.activity_events_of_activities.

create table private.activity_events (
  activity_id uuid not null references public.team_activities (id) on delete cascade,
  event_id    uuid not null references public.club_events (id) on delete cascade,
  primary key (activity_id, event_id)
);
create index activity_events_event_idx on private.activity_events (event_id);

-- No one in the app reads or writes it: a read reaches it through its own function.
alter table private.activity_events enable row level security;
revoke all on private.activity_events from public, anon, authenticated, watch;

-- No activities, or no Events, means all of them. Each step is kept apart (`materialized`) so the cheap tests run
-- first and activity_has_event is asked last, only of the pairs they let through.
create function private.activity_events_checked(p_activities uuid[] default null, p_events uuid[] default null)
returns table (activity_id uuid, event_id uuid)
language sql stable set search_path = '' as $$
  -- Each Event's name is worked out once, not once a pair: private.sport_base is ten regex replaces.
  with evs as materialized (
    select e, x.n, private.sport_base(x.n) as base, private.sport_gender(x.n) as gender,
           -- Every team the Event names anywhere: never fewer than the check itself counts.
           coalesce(e.team_ids, '{}') || e.activity_team || coalesce(e.meet_teams, '{}') as teams
    from public.club_events e, lateral (select coalesce(e.sport, e.activity_name) as n) x
    where e.id = any(coalesce(p_events, array(select c.id from public.club_events c))) and x.n is not null
  ),
  likely as materialized (
    select a, v.e
    from public.team_activities a
    join evs v on coalesce(a.fielded_by, a.team_id) = any(v.teams) or a.coop = any(v.teams)
    where a.id = any(coalesce(p_activities, array(select t.id from public.team_activities t)))
      and private.activity_may_have(a.sport_base, a.sport_gender, v.n, v.base, v.gender, (v.e).sport is null)
  )
  select (l.a).id, (l.e).id from likely l where public.activity_has_event(l.a, l.e)
$$;
revoke execute on function private.activity_events_checked(uuid[], uuid[]) from public;

create function private.activity_events_keep(p_activities uuid[] default null, p_events uuid[] default null)
returns void
language sql security definer set search_path = '' as $$
  -- Only the rows that differ are written: a pair that still holds is left as it is.
  with want as materialized (
    select c.activity_id, c.event_id from private.activity_events_checked(p_activities, p_events) c
  ),
  gone as (
    delete from private.activity_events k
    where k.event_id = any(coalesce(p_events, array(select c.id from public.club_events c)))
      and k.activity_id = any(coalesce(p_activities, array(select t.id from public.team_activities t)))
      and not exists (select 1 from want w where w.activity_id = k.activity_id and w.event_id = k.event_id)
  )
  insert into private.activity_events (activity_id, event_id)
  select w.activity_id, w.event_id from want w
  on conflict do nothing
$$;
revoke execute on function private.activity_events_keep(uuid[], uuid[]) from public;

create function private.activity_events_of_event() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  perform private.activity_events_keep(null, array[new.id]);
  return null;
end $$;
revoke execute on function private.activity_events_of_event() from public;

-- An Event with no sport and no activity name belongs to no activity (the check's first test): it runs nothing.
create trigger activity_events_of_new_event after insert on public.club_events
for each row when (coalesce(new.sport, new.activity_name) is not null)
execute function private.activity_events_of_event();

-- Only a real change to one of the five fields the check reads: a score, a photo or a time runs nothing, and neither
-- does a write that sets a field to what it was.
create trigger activity_events_of_changed_event
after update of sport, activity_name, team_ids, activity_team, meet_teams on public.club_events
for each row when ((old.sport, old.activity_name, old.team_ids, old.activity_team, old.meet_teams)
                   is distinct from (new.sport, new.activity_name, new.team_ids, new.activity_team, new.meet_teams))
execute function private.activity_events_of_event();

-- Once a statement: the teams its rows name, before and after (the school, the team that fields it, its co-op), then
-- every activity of those teams again, the changed rows' sisters included. An update that changed nothing the check
-- reads (a club's meeting times, a note) names no team and runs nothing. sport_base and sport_gender are stored
-- columns: a refresh after their function changed (`set name = name`) changes them and nothing else.
create function private.activity_events_of_activities() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  teams text[];
begin
  if tg_op = 'UPDATE' then
    select array_agg(distinct x.team) into teams
    from was w join changed c on c.id = w.id,
         lateral unnest(array[w.team_id, w.fielded_by, w.coop, c.team_id, c.fielded_by, c.coop]) x(team)
    where (w.team_id, w.name, w.fielded_by, w.coop, w.sort, w.sport_base, w.sport_gender)
            is distinct from (c.team_id, c.name, c.fielded_by, c.coop, c.sort, c.sport_base, c.sport_gender)
      and x.team is not null;
  else
    select array_agg(distinct x.team) into teams
    from changed c, lateral unnest(array[c.team_id, c.fielded_by, c.coop]) x(team)
    where x.team is not null;
  end if;
  if teams is not null then
    perform private.activity_events_keep(
      array(select a.id from public.team_activities a where a.team_id = any(teams) or a.fielded_by = any(teams)), null);
  end if;
  return null;
end $$;
revoke execute on function private.activity_events_of_activities() from public;

create trigger activity_events_of_new_activities after insert on public.team_activities
referencing new table as changed for each statement execute function private.activity_events_of_activities();
create trigger activity_events_of_changed_activities after update on public.team_activities
referencing old table as was new table as changed for each statement execute function private.activity_events_of_activities();
create trigger activity_events_of_deleted_activities after delete on public.team_activities
referencing old table as changed for each statement execute function private.activity_events_of_activities();

-- team_season reads the kept pairs. Copied from 20261220054748_team_season_meet_schedule.sql, the newest that makes
-- it; only the two lines of `ev` that found the activity's Events changed.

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
  -- The activity's own Events, its co-op's included (a JV or a C-squad's "Basketball · JV" aside).
  ev as (
    select e.id, e.title, e.event_date, e.start_time, e.occasion, e.final_score, e.team_ids,
           coalesce(array_position(e.team_ids, a.owner), array_position(e.team_ids, a.coop)) as side,
           (select k from unnest(e.team_ids) k
            where k is distinct from a.owner and k is distinct from a.coop limit 1) as other_id
    from a join private.activity_events k on k.activity_id = a.id
    join public.club_events e on e.id = k.event_id
    where e.status = 'approved' and e.cancelled_at is null and coalesce(e.sport, '') not like '%·%'
  ),
  -- Its games: two teams, one of them its own, the other no tournament the league lists as a team ("Kiffmeyer
  -- Duels", "Dual": team-pages 11, that Event is its meet row's).
  g as (
    select ev.* from ev, a
    where cardinality(ev.team_ids) = 2 and (a.owner = any(ev.team_ids) or a.coop = any(ev.team_ids))
      and coalesce(ev.other_id, '') !~ '(^|-)(duels?|dual|invite|invitational|tournament|classic)(-|$)'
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
  -- The source's own games for the schedule: a game sport's, and a meet sport's duals (gymnastics' decimals kept).
  sg as (
    select (x ->> 'date')::date as d, x ->> 'team_id' as other_id, x ->> 'opponent' as other_name,
           (x ->> 'home')::boolean as home, (x ->> 'us')::numeric as us, (x ->> 'them')::numeric as them
    from s, jsonb_array_elements(s.games) x
    where coalesce(x ->> 'kind', 'dual') = 'dual'
  ),
  -- Its meets of many teams (team-pages 11), the ones to come too: a meet over two days is one row from its first.
  mt as (
    select coalesce((x ->> 'start')::date, (x ->> 'date')::date) as d, (x ->> 'date')::date as last,
           x ->> 'name' as name, x ->> 'round' as round, (x ->> 'place')::int as place, (x ->> 'of')::int as "of",
           x ->> 'score' as score, x ->> 'time' as time
    from s, jsonb_array_elements(s.games) x
    where x ->> 'kind' = 'meet'
  ),
  today as (select (now() at time zone 'America/Chicago')::date as d),
  -- Every game: our Events (a final's score, else the source's for that day and team), then the source's games
  -- that match no Event.
  sched as (
    select g.id, g.event_date as d, g.start_time as time, g.side = 1 as home, g.other_id, null::text as other_name,
           coalesce(case when cardinality(g.final_score) = 2 then g.final_score[g.side] end, m.us) as us,
           coalesce(case when cardinality(g.final_score) = 2 then g.final_score[3 - g.side] end, m.them) as them
    from g left join lateral (
      select sg.us, sg.them from sg
      where sg.d = g.event_date and (sg.other_id is null or sg.other_id = g.other_id) limit 1) m on true
    union all
    select null, sg.d, null, sg.home, sg.other_id, sg.other_name, sg.us, sg.them
    from sg
    where not exists (select 1 from g where g.event_date = sg.d and (sg.other_id is null or sg.other_id = g.other_id))
  ),
  -- Each meet with the Event the app has for it, on one of its days and not a game: the Event of its own name, else
  -- one that names no meet when this is the only meet that day (two meets on one day never share an Event).
  meet_rows as (
    select mt.*, (select ev.id from ev
                  where ev.event_date between mt.d and mt.last and ev.id not in (select g.id from g)
                    and (lower(ev.title) = lower(mt.name)
                         or (not exists (select 1 from mt m2 where lower(m2.name) = lower(ev.title))
                             and (select count(*) from mt m2 where ev.event_date between m2.d and m2.last) = 1))
                  order by lower(ev.title) = lower(mt.name) desc, ev.event_date limit 1) as id
    from mt
  ),
  played as (select max(d) as d from (select d, us from sched union all select d, place from meet_rows) x
              where d < (select d from today) or us is not null),
  shown as (
    select w.* from sched w, played p
    where w.d >= coalesce(make_date(extract(year from p.d - interval '7 months')::int, 8, 1), (select d from today))
  ),
  shown_meets as (
    select m.* from meet_rows m, played p
    where m.d >= coalesce(make_date(extract(year from p.d - interval '7 months')::int, 8, 1), (select d from today))
  ),
  photos as (
    select distinct on (p.url) p.url, p.credit, p.kind, p.added_at
    from public.place_photos p, t, a
    where p.status = 'live'
      and ((p.kind = 'action' and p.entry_id = 'team-' || t.id
            and private.event_subject(null, a.name, null) = any(p.subjects))
        or (p.kind = 'scene' and p.entry_id = any(t.photo_entries)
            and private.event_subject(null, a.name, null) = any(p.subjects))
        or (p.kind = 'event' and p.event_id in (select g.id from g))
        -- A photo of this one activity (its subjects hold 'activity-<id>'): a club whose name gives only the
        -- general subject (Robotics, Yearbook), or one a school-wide scene would misfit (Brass Choir).
        or (p.kind = 'scene' and 'activity-' || a.id::text = any(p.subjects)))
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
    -- Every sport's season (team-pages 11): a game ("dual" for a meet sport's), else a meet of many teams (its name,
    -- round, place of how many and score; "end" its last day when it runs two).
    'schedule', (select coalesce(jsonb_agg(r.row order by r.d, private.start_minutes(r.time) nulls first), '[]')
                 from (
                   select w.d, w.time, jsonb_build_object(
                     'id', w.id, 'date', w.d, 'time', w.time, 'home', w.home,
                     'kind', case when (select s.scoring from s) is not null then 'dual' end,
                     'other', jsonb_build_object('name', coalesce(o.short_name, w.other_name, o.name, w.other_id),
                                                 'logo', o.logo_url),
                     'us', w.us, 'them', w.them, 'card', ec.card) as row
                   from shown w left join public.teams o on o.id = w.other_id
                   left join private.event_cards(array(select x.id from shown x where x.id is not null)) ec
                     on ec.id = w.id
                   union all
                   select m.d, m.time, jsonb_build_object(
                     'id', m.id, 'date', m.d, 'end', case when m.last > m.d then m.last end, 'time', m.time,
                     'kind', 'meet', 'name', m.name, 'round', m.round, 'place', m.place, 'of', m."of",
                     'score', m.score, 'card', ec.card)
                   from shown_meets m
                   left join private.event_cards(array(select x.id from shown_meets x where x.id is not null)) ec
                     on ec.id = m.id
                 ) r),
    'tabs', coalesce((select s.tabs from s), '[]'),
    'players', (select coalesce(jsonb_agg(jsonb_build_object('uni', p.uni, 'name', p.name, 'pos', p.pos,
                                                             'stats', p.stats) order by p.name), '[]')
                from public.player_season_stats p, s
                where p.activity_id = a.id and p.season = s.season and not p.hidden))
  from a, t
$$;
revoke execute on function public.team_season(uuid) from public;
grant execute on function public.team_season(uuid) to anon, authenticated;

-- The first fill: every pair for the Events and activities already here.
select private.activity_events_keep();
