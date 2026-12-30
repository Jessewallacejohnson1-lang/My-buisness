-- A school's page and each activity's next Event read the kept pairs (BP app docs/plans/fast-reads, ticket 05; Jesse's
-- yes 2026-12-30). Both worked out, on every read, which Events to come were each activity's: each Event's name through
-- sport_base and sport_gender, each activity paired with the Events that name its team and pass
-- private.activity_may_have (school-search 06's pre-filter), then the slow check on those pairs. The 5-minute build
-- behind activities_next did that for all 537 activities at once: 1,175 ms a build on the live database. Both now look
-- the pairs up in private.activity_events, which 20261230172700_activity_events_kept.sql keeps right as Events and
-- activities change.
--
-- Adds nothing: new bodies for two functions. Both copied from 20261219030451_meets_every_school.sql, the newest that
-- makes them.
--
--   private.activities_next_build   each activity's first kept Event to come, varsity first (team-pages 05). The rows
--                                   come in the order they always did, by the activity's id, now said in the query.
--                                   The copy (private.activities_next_copy), its job and how often it runs are as
--                                   they were.
--   public.team_page                `hits` is each activity's kept Events from yesterday on; `evs` and `pairs` are
--                                   gone, and `acts` no longer works out each activity's name. Everything after
--                                   `hits` is word for word as it was.
-- Neither calls activity_has_event, private.activity_may_have, sport_base or sport_gender any more.
--
-- Measured on the story database (PGlite, M4 Air, 2026-12-30), 4,600 Events and 1,077 activities of 39 schools, each
-- function as it was and as it is side by side in one database, the median of 15 rounds (BP app
-- docs/plans/fast-reads/assets/05-before-after):
--   the build, every school     729.7 ms before (28.53 yardsticks), 30.8 ms after (1.20)
--   the copy refreshed          740.7 ms before (29.14 yardsticks), 40.4 ms after (1.60)
--   a school's page, signed out 34.3 ms before (1.34 yardsticks), 3.4 ms after (0.13), a school of 65 activities
-- The build's rows: 551 of 551 the same in the same place. The pages: 39 of 39 schools the same in every field when no
-- two Events of an activity share a day and a time. When two do, the page's order (level, day, time) never said which is
-- "next": the day and time shown are the same, and the Event named may be the other one, as it could on any read before.
-- The live database's times are fast-reads 09's.
--
-- Roll back: both bodies from 20261219030451_meets_every_school.sql.

CREATE OR REPLACE FUNCTION private.activities_next_build(p_teams text[])
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  -- p_teams' activities in the order the build always gave them, each with the first of its kept Events to come:
  -- varsity first (team-pages 05), then soonest.
  select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'date', n.event_date, 'time', n.start_time) order by a.id), '[]'::jsonb)
  from public.team_activities a
  join public.teams t on t.id = a.team_id and t.local
  cross join lateral (
    select e.event_date, e.start_time
    from private.activity_events k
    join public.club_events e on e.id = k.event_id
    where k.activity_id = a.id
      and e.status = 'approved' and e.cancelled_at is null
      and e.event_date >= (now() at time zone 'America/Chicago')::date
    order by private.below_varsity(e.sport), e.event_date, e.start_time
    limit 1) n
  where a.team_id = any(p_teams)
$function$;
revoke execute on function private.activities_next_build(text[]) from public;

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
                 order by private.below_varsity(h.sport), h.event_date, h.start_time
                 limit 1)) order by a.sort)
      from acts a), '[]'::jsonb),
    'events', coalesce((
      select jsonb_agg(jsonb_build_object('id', h.id, 'title', h.title, 'date', h.event_date, 'time', h.start_time,
                                          'location', h.location, 'activity', h.activity)
                       order by h.event_date, h.start_time, h.sort)
      from (select distinct on (id) * from hits order by id, sort) h), '[]'::jsonb))
  from t
$function$;
revoke execute on function public.team_page(uuid) from public;
grant execute on function public.team_page(uuid) to anon, authenticated;
