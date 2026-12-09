-- A school's activity row shows its next varsity game (Jesse, 2026-12-09, BP app team-pages 05): Cathedral's Girls
-- Hockey row said "Sat, Dec 12 · 5 PM", the JV game, and its team page 7 PM, the varsity game. Now a JV, B-, C-squad,
-- grade or middle school game shows only when the activity has no varsity game ahead. " · CI" (adapted sports' top
-- level) counts as varsity, as in the Town feed (20261209042847_feed_varsity_only.sql). The only change to
-- activities_next_build is the order; the copy is rebuilt at once.
--
-- Roll back: re-run 20261207210249_activities_next_copy.sql's activities_next_build, then
-- `refresh materialized view private.activities_next_copy; drop function private.below_varsity(text)`.

-- A game below varsity, by its sport's level: "Girls Hockey · JV", "Basketball · C-squad", "Volleyball · 8th Grade".
create or replace function private.below_varsity(p_sport text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(p_sport ~* ' · (JV|[A-C][0-9]?-squad|[0-9]+th|MS|Middle school)\M', false)
$$;

create or replace function private.activities_next_build(p_teams text[])
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with acts as materialized (
    select a, a.id, coalesce(a.fielded_by, a.team_id) as fielder, a.coop,
           private.sport_base(a.name) as base, private.sport_gender(a.name) as gender
    from public.team_activities a
    join public.teams t on t.id = a.team_id and t.local
    where a.team_id = any(p_teams)),
  evs as materialized (
    select e, k.team, x.n, private.sport_base(x.n) as base, private.sport_gender(x.n) as gender
    from public.club_events e,
         lateral (select coalesce(e.sport, e.activity_name) as n) x,
         lateral (select distinct unnest(array_append(coalesce(e.team_ids, '{}'), e.activity_team)) as team) k
    where e.status = 'approved' and e.cancelled_at is null
      and e.event_date >= (now() at time zone 'America/Chicago')::date
      and k.team in (select fielder from acts union select coop from acts)),
  pairs as materialized (
    select a.id, a.a, v.e, (v.e).event_date, (v.e).start_time
    from acts a cross join lateral unnest(array[a.fielder, a.coop]) f(team) join evs v on v.team = f.team
    where private.activity_may_have(a.base, a.gender, v.n, v.base, v.gender, (v.e).sport is null))
  select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'date', n.event_date, 'time', n.start_time)), '[]'::jsonb)
  from (select distinct on (id) id, a from pairs order by id) a
  -- An activity's pairs varsity first (team-pages 05), then soonest first, asked in turn until one is its: the inner order and `offset 0` keep the
  -- planner from asking every pair before sorting.
  cross join lateral (
    select c.event_date, c.start_time
    from (select p.e, p.event_date, p.start_time from pairs p where p.id = a.id
          order by private.below_varsity((p.e).sport), p.event_date, p.start_time offset 0) c
    where public.activity_has_event(a.a, c.e)
    order by private.below_varsity((c.e).sport), c.event_date, c.start_time
    limit 1) n
$$;
revoke execute on function private.activities_next_build(text[]) from public;

refresh materialized view private.activities_next_copy;
