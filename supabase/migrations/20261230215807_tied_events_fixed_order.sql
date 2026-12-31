-- Two Events at one time come in a fixed order (BP app docs/plans/fast-reads, ticket 08; the agent's default,
-- 2026-12-30, which Jesse sees at the end of the spec run). A school's page, an activity's Events and an activity's games
-- are ordered by day and time, and the school feed names an Event of two activities by the first in the school's
-- list. None said which comes first when two are equal there, so the database gave whichever it read first: the
-- reads of fast-reads 05, 06 and 07 could answer another way than the reads before them, and one read could answer
-- one way today and another tomorrow. On the live database 7 pairs of games share a school, a sport, a day and a
-- time (read-only count, 2026-12-30), and no two activities share a school and a place in its list.
--
-- The rule, one for all four: after the order each read has today, the Event's title, then its id (as get_day_games
-- already ends). For the school feed's pick between two activities: the activity's name, then its id. A game then
-- comes before its JV twin, whose title is the same with " · JV" after it. Nothing else of any order changes.
--
-- Adds nothing: new bodies for five functions, each copied from the newest migration that makes it and made with
-- `create or replace`, so its grants stay.
--
--   public.team_page        from 20261230192734_school_page_reads_kept_pairs.sql. An activity's `next`: level, day,
--                           time, then title and id. Its `events` list: day, time, place in the school's list,
--                           then title and id; an Event of two activities at one place there is named by the first
--                           by name, then id, as the school feed names it. Its `games`: the 5 kept and their order,
--                           day, time, then title and id.
--   public.team_season      from 20261230172700_activity_events_kept.sql. Its `next`: day, time, then title and id.
--                           Its `schedule`: day, start, then the Event's title (a meet's name) and id. The Event a
--                           meet takes when several on its day fit alike: title, then id.
--   public.school_feed      from 20261230201347_school_feed_my_changes_kept_pairs.sql. `hits` picks an Event's
--                           activity by its place in the list, then name and id; `acts` carries the name. A school
--                           has one activity of a name, so the id never decides today.
--   public.activity_games   from 20261230205110_activity_games_day_games_kept_pairs.sql. The 5 to come, the 5 played
--                           and their order: day, time, then title and id.
--   public.activity_events  from the same. The 20 kept and their order: day, time, then title and id.
-- private.activities_next_build is not remade: it gives only its first Event's day and time, which two tied Events
-- share, so its answer was fixed already.
--
-- Measured on the story database (PGlite, M4 Air, 2026-12-30), 4,600 Events and 1,077 activities of 39 schools with
-- co-op games, each function as fast-reads 05 to 07 left it and as it is here side by side in one database (BP app
-- docs/plans/fast-reads/assets/08-before-after):
--   with every Event of a day at its own minute, so nothing ties: every row the same in the same place, every field.
--     A school's page 39 of 39 schools (1,077 activities, 5,558 events, 140 games), signed out and signed in; the
--     school feed 7,263 of 7,263 rows whole, with 20 cards and with none, and 6,715 of 6,715 by id; an activity's
--     games 1,485 of 1,485 rows and its Events 4,723 of 4,723, all 1,077 activities.
--   as the Town stands (1,374 kept Events share their activity, day and time with another): the rows that differ are
--     the tied ones and no others. A school's page 1,045 of 1,077 activities (the other 32 name the other of two
--     tied Events as next); the school feed 7,263 of 7,263 rows; an activity's games 1,404 of 1,485 rows (81 tied),
--     its Events 4,264 of 4,723 (459 tied); 0 rows differ any other way.
--   times there, the median of 15 rounds, before and after:
--     a school's page, a co-op school        4.3 ms (0.17 yardsticks) and 4.3 ms (0.17)
--     a school's feed, its first 20 cards    24.8 ms (0.99 yardsticks) and 25.3 ms (0.98)
--     an activity's games, 5 cards           6.9 ms (0.23 yardsticks) and 6.8 ms (0.23)
--     an activity's Events, 19 rows          2.0 ms (0.07 yardsticks) and 2.0 ms (0.07)
--
--
-- The rest of team_page and all of team_season came in the spec's fix pass, measured the same way in the same Town,
-- each added school's sports with a season (440 seasons; BP app docs/plans/fast-reads/assets/10-fix-pass), against
-- team_page as the lines above measured it and team_season from 20261230172700:
--   nothing ties (each Event at its own minute, a meet only on a day with one Event that is not a game): every row the
--     same in the same place, every field, signed out and signed in. A school's page 39 of 39 schools (1,077
--     activities, 5,558 events, 140 games); a Team page's season 1,077 of 1,077 activities (325 next games, 6,604
--     schedule rows, 814 of them a meet with its Event).
--   as the Town stands: the rows that differ are tied ones and no others. A school's page: events 4,988 of 5,558 (570
--     tied), games 128 of 140 (12 tied). A season: next 314 of 325 (11 tied), schedule rows 6,484 of 6,897 (413
--     tied); 0 rows differ any other way.
--   times where nothing ties, the median of 15 rounds, before and after:
--     a school's page, a co-op school        4.2 ms (0.17 yardsticks) and 4.3 ms (0.17)
--     a season, a game sport, 34 rows        18.5 ms (0.74 yardsticks) and 18.5 ms (0.74)
--     a season, a meet sport, 17 rows        20.5 ms (0.82 yardsticks) and 20.6 ms (0.82)
--     a season, a co-op, 68 rows             27.9 ms (1.12 yardsticks) and 27.9 ms (1.12)
--
-- Roll back: each body from the migration named beside it above.

-- From 20261230192734_school_page_reads_kept_pairs.sql, word for word but the activity's name in `hits`, each game's
-- title and id beside it in `games`, and the orders: an activity's `next`, the 5 `games` kept and their order, the
-- `events` list, and the activity that names an Event of two.
CREATE OR REPLACE FUNCTION public.team_page(p_team uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with t as (select * from public.teams where uuid = p_team and local),
  acts as materialized (
    select a, a.id, a.sort
    from t join public.team_activities a on a.team_id = t.id),
  -- Each activity's kept Events from yesterday on (the events card's Yesterday, school-search 06).
  hits as materialized (
    select a.id as activity, a.sort, (a.a).name as activity_name, e.id, e.title, e.event_date, e.start_time,
           e.location, e.sport
    from acts a
    join private.activity_events k on k.activity_id = a.id
    join public.club_events e on e.id = k.event_id
    where e.status = 'approved' and e.cancelled_at is null
      and e.event_date >= (now() at time zone 'America/Chicago')::date - 1)
  select jsonb_build_object(
    'id', t.uuid, 'name', coalesce(t.school_name, t.name), 'short', t.short_name, 'logo', t.logo_url,
    'colors', t.colors,
    'games', coalesce((
      -- Two at one day and time: by title, then id, in the 5 kept and in their order (fast-reads 08).
      select jsonb_agg(g order by g ->> 'date', g ->> 'time', x.title, x.id)
      from (
        select jsonb_build_object('id', e.id, 'sport', e.sport, 'date', e.event_date,
                                  'time', e.start_time, 'location', e.location,
                                  'other', coalesce(o.short_name, o.name,
                                                    e.team_ids[case when e.team_ids[1] = t.id then 2 else 1 end])) as g,
               e.title, e.id
        from public.club_events e
        left join public.teams o on o.id = e.team_ids[case when e.team_ids[1] = t.id then 2 else 1 end]
        where t.id = any(e.team_ids) and e.status = 'approved' and e.cancelled_at is null
          and not e.followers_only
          and e.event_date >= (now() at time zone 'America/Chicago')::date
        order by e.event_date, e.start_time, e.title, e.id
        limit 5
      ) x), '[]'::jsonb),
    'activities', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', a.id, 'name', (a.a).name, 'note', (a.a).note, 'kind', (a.a).kind, 'meets', (a.a).meets,
        'following', exists (select 1 from public.town_follows f where f.follower_id = auth.uid()
                             and f.target_type = 'activity' and f.target_id = a.id),
        'next', (select jsonb_build_object('id', h.id, 'title', h.title, 'date', h.event_date, 'time', h.start_time)
                 from hits h
                 where h.activity = a.id and h.event_date >= (now() at time zone 'America/Chicago')::date
                 -- Its next varsity game; a JV or lower one only when none is ahead (team-pages 05).
                 -- Two at one level, day and time: by title, then id (fast-reads 08).
                 order by private.below_varsity(h.sport), h.event_date, h.start_time, h.title, h.id
                 limit 1)) order by a.sort)
      from acts a), '[]'::jsonb),
    'events', coalesce((
      select jsonb_agg(jsonb_build_object('id', h.id, 'title', h.title, 'date', h.event_date, 'time', h.start_time,
                                          'location', h.location, 'activity', h.activity)
                       -- Two at one day, time and place in the list: by title, then id. An Event of two
                       -- activities at one place there is named by the first by name, then id, as the school
                       -- feed names it (fast-reads 08).
                       order by h.event_date, h.start_time, h.sort, h.title, h.id)
      from (select distinct on (id) * from hits order by id, sort, activity_name, activity) h), '[]'::jsonb))
  from t
$function$;

-- From 20261230201347_school_feed_my_changes_kept_pairs.sql, word for word but the activity's name in `acts` and the
-- order that picks an Event's activity in `hits`.
CREATE OR REPLACE FUNCTION public.school_feed(p_team uuid, p_cards integer default null, p_ids uuid[] default null)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with today as (select (now() at time zone 'America/Chicago')::date as d),
  t as (select * from public.teams where uuid = p_team and local),
  acts as materialized (
    select a.id, a.sort, a.name, coalesce(a.fielded_by, a.team_id) as fielder, a.coop
    from t join public.team_activities a on a.team_id = t.id),
  -- Asked by id, only those: the Events that name one of the school's teams, from 30 days back.
  evs as materialized (
    select e.id
    from public.club_events e,
         lateral (select distinct unnest((array_append(coalesce(e.team_ids, '{}'), e.activity_team) || coalesce(e.meet_teams, '{}'))) as team) k
    where e.status = 'approved' and e.cancelled_at is null
      and e.event_date >= (select d from today) - 30
      and e.id = any (p_ids)
      and k.team in (select fielder from acts union select coop from acts)),
  -- Each kept Event of the school's activities from 30 days back, once, with its first activity in the page's order;
  -- of two at one place in that order, the first by name, then id (fast-reads 08).
  hits as materialized (
    select distinct on (e.id) e.id, a.id as activity, e.event_date as day,
           private.start_minutes(e.start_time) as mins,
           e.final_score is not null and e.event_date = (select d from today) - 1 as last_final
    from acts a
    join private.activity_events k on k.activity_id = a.id
    join public.club_events e on e.id = k.event_id
    where p_ids is null
      and e.status = 'approved' and e.cancelled_at is null
      and e.event_date >= (select d from today) - 30
    order by e.id, a.sort, a.name, a.id),
  -- Each row's place on the page: coming (yesterday's finals on top, then soonest), then past (newest first).
  placed as (
    select h.*, row_number() over (order by not h.coming,
             case when h.coming then not h.last_final end, case when h.coming then h.day end,
             case when h.coming then h.mins end nulls first,
             case when not h.coming then h.day end desc, case when not h.coming then h.mins end desc nulls last,
             h.id) as pos
    from (select h.*, h.day >= (select d from today) or h.last_final as coming from hits h) h),
  cards as (
    select p.coming, p.pos,
           coalesce(ec.card || jsonb_build_object('activity', p.activity),
                    jsonb_build_object('id', p.id, 'activity', p.activity, 'event_date', p.day)) as card
    from placed p
    left join private.event_cards(array(select id from placed where p_cards is null or pos <= p_cards)) ec
      on ec.id = p.id)
  select case when p_ids is not null then jsonb_build_object('cards', coalesce(
      (select jsonb_agg(ec.card) from private.event_cards(array(select distinct v.id from evs v)) ec), '[]'::jsonb))
    else jsonb_build_object(
      'coming', coalesce((select jsonb_agg(c.card order by c.pos) from cards c where c.coming), '[]'::jsonb),
      'past', coalesce((select jsonb_agg(c.card order by c.pos) from cards c where not c.coming), '[]'::jsonb)) end
  from t
$function$;

-- From 20261230205110_activity_games_day_games_kept_pairs.sql, word for word but each game's title in `games` and
-- `picked`, and the title and id at the end of the three orders.
create or replace function public.activity_games(p_activity uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with today as (select (now() at time zone 'America/Chicago')::date as d),
  games as (
    select e.id, e.title, e.event_date, e.start_time, e.event_date >= (select d from today) as coming
    from private.activity_events k
    join public.club_events e on e.id = k.event_id
    where k.activity_id = p_activity and e.status = 'approved' and e.cancelled_at is null
      and cardinality(e.team_ids) = 2 and e.sport is not null
  ),
  -- Two at one day and time: by title, then id, here and in `ranked` (fast-reads 08).
  picked as (
    (select id, title, 0 as part, event_date, start_time from games where coming
     order by event_date, start_time, title, id limit 5)
    union all
    (select id, title, 1 as part, event_date, start_time from games where not coming
     order by event_date desc, start_time desc, title, id limit 5)
  ),
  ranked as (
    select id, row_number() over (order by part,
             case when part = 0 then event_date end, case when part = 0 then start_time end,
             case when part = 1 then event_date end desc, case when part = 1 then start_time end desc,
             title, id) as n
    from picked
  )
  select coalesce(jsonb_agg(ec.card order by r.n), '[]'::jsonb)
  from ranked r
  join private.event_cards(array(select id from ranked where n <= 5)) ec on ec.id = r.id
  where r.n <= 5
$$;

-- From 20261230205110_activity_games_day_games_kept_pairs.sql, word for word but the title and id at the end of its
-- two orders.
create or replace function public.activity_events(p_activity uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  -- Two at one day and time: by title, then id, in the 20 kept and in their order (fast-reads 08).
  select coalesce(jsonb_agg(x order by x ->> 'date', x ->> 'time', x ->> 'title', (x ->> 'id')::uuid), '[]'::jsonb)
  from (
    select jsonb_build_object('id', e.id, 'title', e.title, 'date', e.event_date, 'time', e.start_time,
                              'location', e.location) as x
    from private.activity_events k
    join public.club_events e on e.id = k.event_id
    where k.activity_id = p_activity and e.status = 'approved' and e.cancelled_at is null
      and e.event_date >= (now() at time zone 'America/Chicago')::date
    order by e.event_date, e.start_time, e.title, e.id
    limit 20
  ) y
$$;

-- From 20261230172700_activity_events_kept.sql, word for word but each game's title in `sched`, and the title and id
-- at the end of three orders: the Event picked for a meet (`meet_rows`), `next`, and the rows of `schedule` (a meet's
-- row goes by the meet's name, then its Event's id).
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
           coalesce(case when cardinality(g.final_score) = 2 then g.final_score[3 - g.side] end, m.them) as them,
           g.title
    from g left join lateral (
      select sg.us, sg.them from sg
      where sg.d = g.event_date and (sg.other_id is null or sg.other_id = g.other_id) limit 1) m on true
    union all
    select null, sg.d, null, sg.home, sg.other_id, sg.other_name, sg.us, sg.them, null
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
                  -- Two that fit alike on one day: by title, then id (fast-reads 08).
                  order by lower(ev.title) = lower(mt.name) desc, ev.event_date, ev.title, ev.id limit 1) as id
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
             -- Two at one day and time: by title, then id (fast-reads 08).
             order by g.event_date, g.start_time, g.title, g.id limit 1),
    'results', (select coalesce(jsonb_agg(jsonb_build_object(
                    'date', r.d, 'other', coalesce(o.short_name, r.other_name, o.name, r.other_id),
                    'logo', o.logo_url, 'home', r.home, 'us', r.us, 'them', r.them, 'round', r.round)
                  order by r.d desc), '[]')
                from results r left join public.teams o on o.id = r.other_id),
    -- Every sport's season (team-pages 11): a game ("dual" for a meet sport's), else a meet of many teams (its name,
    -- round, place of how many and score; "end" its last day when it runs two).
    -- Two rows at one day and time: by the Event's title (a meet's name), then its id (fast-reads 08).
    'schedule', (select coalesce(jsonb_agg(r.row order by r.d, private.start_minutes(r.time) nulls first,
                                           r.title, r.id), '[]')
                 from (
                   select w.d, w.time, w.title, w.id, jsonb_build_object(
                     'id', w.id, 'date', w.d, 'time', w.time, 'home', w.home,
                     'kind', case when (select s.scoring from s) is not null then 'dual' end,
                     'other', jsonb_build_object('name', coalesce(o.short_name, w.other_name, o.name, w.other_id),
                                                 'logo', o.logo_url),
                     'us', w.us, 'them', w.them, 'card', ec.card) as row
                   from shown w left join public.teams o on o.id = w.other_id
                   left join private.event_cards(array(select x.id from shown x where x.id is not null)) ec
                     on ec.id = w.id
                   union all
                   select m.d, m.time, m.name, m.id, jsonb_build_object(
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
