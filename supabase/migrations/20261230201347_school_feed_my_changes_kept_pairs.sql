-- A school's feed and "what changed for me" read the kept pairs (BP app docs/plans/fast-reads, ticket 06; Jesse's yes
-- 2026-12-30). Both worked out, on every read, which Events were each activity's. The school feed put each of the
-- school's Events of the last 30 days on through sport_base and sport_gender, paired each with the school's activities
-- that pass private.activity_may_have (school-feed 06's pre-filter), then asked the slow check of those pairs. The bell
-- (get_my_changes, read on every app open) asked the check of every activity its reader follows for every changed
-- Event to come that names a team, likely or not: 116 such Events on the live database on 2026-12-30. Both now look
-- the pairs up in private.activity_events, which 20261230172700_activity_events_kept.sql keeps right as Events and
-- activities change.
--
-- Adds nothing: new bodies for two functions, each copied from the newest migration that makes it.
--
--   public.school_feed      from 20261221201823_school_feed_pages.sql. `hits` is each kept Event of the school's
--                           activities from 30 days back, with its first activity in the page's order; `pairs` is
--                           gone and `acts` no longer works out each activity's name. `evs` is read only when the
--                           feed is asked by id (p_ids), as it was, and no longer works out each Event's name.
--                           Everything after `hits` is word for word as it was. It runs as its owner, so it reads the
--                           table itself, as team_season and team_page do.
--   public.get_my_changes   from 20261219030451_meets_every_school.sql. `my_kept` is the kept pairs of the activities
--                           the caller follows, read once a read through private.activity_events_of (the bell runs
--                           as its caller, as the Town feed does), and the pick of what an Event is named by joins
--                           it. Nothing else in it changes.
-- Neither calls the slow check any more.
--
-- Measured on the story database (PGlite, M4 Air, 2026-12-30), 4,600 Events and 1,077 activities of 39 schools, 423
-- of the Events to come moved or called off, each function as it was and as it is side by side in one database, the
-- median of 15 rounds (BP app docs/plans/fast-reads/assets/06-before-after):
--   the bell, 45 activities starred       1,067.0 ms before (40.75 yardsticks), 41.4 ms after (1.48), 83 rows
--   the bell, 6 whole schools followed    1,038.3 ms before (37.61 yardsticks), 86.3 ms after (3.21), 158 rows
--   the bell, Going and hearts alone      25.5 ms before (1.02 yardsticks), 23.1 ms after (0.92), 58 rows
--   a school's feed, its first 20 cards   50.3 ms before (1.96 yardsticks), 16.4 ms after (0.64), 65 activities
--   a school's feed, whole                75.8 ms before (2.98 yardsticks), 41.7 ms after (1.64)
-- Every row the same in the same place: the feed 7,198 of 7,198 rows over 39 schools, whole, with 20 cards and with
-- none, and 6,652 of 6,652 cards by id, signed out and signed in; the bell 661 of 661 rows over seven readers. One
-- thing can differ, and not on today's rows: an Event of two activities that hold one place in their school's list
-- (`sort`) is named by either, as it could be on any read before; no two activities share a place on the live database
-- (2026-12-30). The live database's times are fast-reads 09's.
--
-- Roll back: school_feed's body from 20261221201823_school_feed_pages.sql, get_my_changes' from
-- 20261219030451_meets_every_school.sql.

CREATE OR REPLACE FUNCTION public.school_feed(p_team uuid, p_cards integer default null, p_ids uuid[] default null)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with today as (select (now() at time zone 'America/Chicago')::date as d),
  t as (select * from public.teams where uuid = p_team and local),
  acts as materialized (
    select a.id, a.sort, coalesce(a.fielded_by, a.team_id) as fielder, a.coop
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
  -- Each kept Event of the school's activities from 30 days back, once, with its first activity in the page's order.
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
    order by e.id, a.sort),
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

CREATE OR REPLACE FUNCTION public.get_my_changes(p_now timestamp with time zone DEFAULT now())
 RETURNS TABLE(card jsonb, changed_at timestamp with time zone, moved_from jsonb, followed text, followed_logo text)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  with town as (
    select (p_now at time zone 'America/Chicago')::date as today
  ),
  -- What the caller follows of the schools: get_town_feed's my_activities and my_schools. Each activity starred
  -- (`ord` 1), then the activities of a whole school followed that play under another team's name (3), named by the
  -- school as a whole school's are (2). `fielder` and `coop`: the teams it plays as.
  my_activities as (
    select m.a, m.label, m.logo, m.ord, coalesce((m.a).fielded_by, (m.a).team_id) as fielder, (m.a).coop as coop
    from (
      select a, t.short_name || ' ' || a.name as label, t.logo_url as logo, 1 as ord
      from public.town_follows f
      join public.team_activities a on a.id = f.target_id
      join public.teams t on t.id = a.team_id
      where f.follower_id = auth.uid() and f.target_type = 'activity'
      union all
      select a, t.short_name, t.logo_url, 3
      from public.town_follows f
      join public.teams t on t.uuid = f.target_id
      join public.team_activities a on a.team_id = t.id
      where f.follower_id = auth.uid() and f.target_type = 'team'
        and (a.fielded_by is not null or a.coop is not null)) m
  ),
  my_schools as (
    select t.id, t.short_name as label, t.logo_url as logo
    from public.town_follows f
    join public.teams t on t.uuid = f.target_id
    where f.follower_id = auth.uid() and f.target_type = 'team'
  ),
  -- Each whole row as `ev`.
  changed as (
    select e as ev, coalesce(e.cancelled_at, e.moved_at) as changed_at,
           exists (select 1 from public.event_rsvps r where r.event_id = e.id and r.user_id = auth.uid()) as going,
           -- Hearted (inside-cards 16): told when it's called off, never when it moves.
           exists (select 1 from public.event_likes l where l.event_id = e.id and l.user_id = auth.uid()) as hearted
    from public.club_events e cross join town
    where auth.uid() is not null
      and e.status = 'approved'
      and e.kind = 'event'
      and e.event_date >= town.today
      and coalesce(e.cancelled_at, e.moved_at) is not null
  ),
  -- Which of those Events are kept as an activity's the caller follows (fast-reads 06), read once a read.
  my_kept as materialized (
    select k.activity_id, k.event_id
    from private.activity_events_of(array(select (m.a).id from my_activities m)) k
    where k.event_id in (select (c.ev).id from changed c)
  ),
  told as (
    select (c.ev).*, c.changed_at, c.going, fl.label, fl.logo, fl.side
    from changed c
    -- The activity or school followed that this Event is of: an activity starred first, then the whole school,
    -- then a school whose activity plays in it under another team's name; a school named with the Event's sport or
    -- activity ("Apollo Football"). `side`: the first pick that is a side of the game, the co-op's team when the
    -- co-op plays, else its own (the Town feed's game.mine, daily-tab 27).
    left join lateral (
      select (array_agg(x.label order by x.ord, x.label))[1] as label,
             (array_agg(x.logo order by x.ord, x.label))[1] as logo,
             (array_agg(x.team order by x.ord, x.label) filter (where x.team = any((c.ev).team_ids)))[1] as side
      from (
        select m.label || case when m.ord = 3 then coalesce(' ' || coalesce((c.ev).sport, (c.ev).activity_name), '')
                               else '' end as label,
               m.logo, m.ord,
               case when m.coop = any((array_append(coalesce((c.ev).team_ids, '{}'), (c.ev).activity_team) || coalesce((c.ev).meet_teams, '{}')))
                    then m.coop else m.fielder end as team
        from my_activities m
        join my_kept k on k.activity_id = (m.a).id and k.event_id = (c.ev).id
        union all
        select s.label || coalesce(' ' || coalesce((c.ev).sport, (c.ev).activity_name), ''), s.logo, 2, s.id
        from my_schools s
        where s.id = any((c.ev).team_ids) or s.id = (c.ev).activity_team or s.id = any((c.ev).meet_teams)) x
      ) fl on true
    where c.going or (c.hearted and (c.ev).cancelled_at is not null)
       or (fl.label is not null and c.changed_at > p_now - interval '7 days')
  )
  -- The Event card, asked once for all of the rows: its game carries the score, and your side as game.mine.
  select coalesce(case when t.side is not null and jsonb_typeof(ec.card->'game') = 'object'
                       then jsonb_set(ec.card, '{game,mine}',
                                      (select to_jsonb(tm.uuid) from public.teams tm where tm.id = t.side)) end,
                  ec.card),
         t.changed_at, case when t.cancelled_at is null then t.moved_from end, t.label, t.logo
  from told t
  join private.event_cards(array(select x.id from told x)) ec on ec.id = t.id
  order by t.changed_at desc, t.id
$function$;
