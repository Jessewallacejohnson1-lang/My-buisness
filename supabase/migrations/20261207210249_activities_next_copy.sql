-- Search's next day under each school activity is built once every 5 minutes (BP app launch-ready 15, fix 3; Jesse's
-- pick, 2026-12-07). With 5 people at once, activities_next took 2.4 s, 3.1 s at worst: each read paired every
-- activity with every coming game again (about 1 s of the database), and the answer is the same for everyone. Now a
-- read takes the copy when it is today's and under 10 minutes old; else it builds, as before. A new or moved game
-- reaches Search within 5 minutes.
--
--   private.activities_next_build(teams)  20261113173613_co_op_teams.sql's activities_next, as it was.
--   private.activities_next_copy          each local activity's next day, refreshed by the 'activities-next' job.
--   public.activities_next(teams)         the copy's rows for those schools, or built.
--
-- Roll back: `select cron.unschedule('activities-next')`, 20261113173613_co_op_teams.sql's activities_next, then
-- `drop materialized view private.activities_next_copy; drop function private.activities_next_build(text[])`.

create function private.activities_next_build(p_teams text[])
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
  -- An activity's pairs soonest first, asked in turn until one is its: the inner order and `offset 0` keep the
  -- planner from asking every pair before sorting.
  cross join lateral (
    select c.event_date, c.start_time
    from (select p.e, p.event_date, p.start_time from pairs p where p.id = a.id
          order by p.event_date, p.start_time offset 0) c
    where public.activity_has_event(a.a, c.e)
    order by c.event_date, c.start_time
    limit 1) n
$$;
revoke execute on function private.activities_next_build(text[]) from public;

-- Every local school's activities at once: each activity's answer is its own, whichever schools are asked with it.
create materialized view private.activities_next_copy as
  select n.item ->> 'id' as id, a.team_id, n.item,
         (now() at time zone 'America/Chicago')::date as day,
         now() as built_at
  from jsonb_array_elements(private.activities_next_build(array(select t.id from public.teams t where t.local))) n(item)
  join public.team_activities a on a.id::text = n.item ->> 'id';
create unique index activities_next_copy_id_idx on private.activities_next_copy (id);
revoke all on private.activities_next_copy from public, anon, authenticated;

create or replace function public.activities_next(p_teams text[])
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  -- An empty copy is never fresh, so a database with no games yet builds.
  select case
    when exists (select 1 from private.activities_next_copy c
                 where c.day = (now() at time zone 'America/Chicago')::date
                   and c.built_at > now() - interval '10 minutes')
      then (select coalesce(jsonb_agg(c.item order by c.id), '[]'::jsonb)
            from private.activities_next_copy c where c.team_id = any(p_teams))
    else private.activities_next_build(p_teams)
  end
$$;

select cron.schedule('activities-next', '2-59/5 * * * *',
                     $$refresh materialized view concurrently private.activities_next_copy$$);
