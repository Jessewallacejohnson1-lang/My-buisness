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
-- Adds nothing: new bodies for four functions, each copied from the newest migration that makes it and made with
-- `create or replace`, so its grants stay.
--
--   public.team_page        from 20261230192734_school_page_reads_kept_pairs.sql. An activity's `next`: level, day,
--                           time, then title and id.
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
-- Roll back: each body from the migration named beside it above.

-- From 20261230192734_school_page_reads_kept_pairs.sql, word for word but the order of an activity's `next`.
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
    select a.id as activity, a.sort, e.id, e.title, e.event_date, e.start_time, e.location, e.sport
    from acts a
    join private.activity_events k on k.activity_id = a.id
    join public.club_events e on e.id = k.event_id
    where e.status = 'approved' and e.cancelled_at is null
      and e.event_date >= (now() at time zone 'America/Chicago')::date - 1)
  select jsonb_build_object(
    'id', t.uuid, 'name', coalesce(t.school_name, t.name), 'short', t.short_name, 'logo', t.logo_url,
    'colors', t.colors,
    'games', coalesce((
      select jsonb_agg(g order by g ->> 'date', g ->> 'time')
      from (
        select jsonb_build_object('id', e.id, 'sport', e.sport, 'date', e.event_date,
                                  'time', e.start_time, 'location', e.location,
                                  'other', coalesce(o.short_name, o.name,
                                                    e.team_ids[case when e.team_ids[1] = t.id then 2 else 1 end])) as g
        from public.club_events e
        left join public.teams o on o.id = e.team_ids[case when e.team_ids[1] = t.id then 2 else 1 end]
        where t.id = any(e.team_ids) and e.status = 'approved' and e.cancelled_at is null
          and not e.followers_only
          and e.event_date >= (now() at time zone 'America/Chicago')::date
        order by e.event_date, e.start_time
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
                       order by h.event_date, h.start_time, h.sort)
      from (select distinct on (id) * from hits order by id, sort) h), '[]'::jsonb))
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
