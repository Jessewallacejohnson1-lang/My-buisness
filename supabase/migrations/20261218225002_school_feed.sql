-- A school's page as a feed of its Events (BP app school-feed 02; Jesse's yes by name, 2026-12-17: "yes to all" to
-- "one new live database read that shows a school's Events as cards"). The Events `team_page` already picks for the
-- school, each as the Town card `private.event_cards` draws, with the activity it is for ('activity', the chips'
-- and school-feed 03's key). 'coming': today on, soonest first, yesterday's finals on top (Jesse's yes, 2026-12-17);
-- 'past': the 30 days before today, newest first. Adds a read only: no table, column or row changes.

create function public.school_feed(p_team uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with today as (select (now() at time zone 'America/Chicago')::date as d),
  t as (select * from public.teams where uuid = p_team and local),
  acts as materialized (
    select a, a.id, a.sort, coalesce(a.fielded_by, a.team_id) as fielder, a.coop,
           private.sport_base(a.name) as base, private.sport_gender(a.name) as gender
    from t join public.team_activities a on a.team_id = t.id),
  -- team_page's own pick, from 30 days back.
  evs as materialized (
    select e, k.team, x.n, private.sport_base(x.n) as base, private.sport_gender(x.n) as gender
    from public.club_events e,
         lateral (select coalesce(e.sport, e.activity_name) as n) x,
         lateral (select distinct unnest(array_append(coalesce(e.team_ids, '{}'), e.activity_team)) as team) k
    where e.status = 'approved' and e.cancelled_at is null
      and e.event_date >= (select d from today) - 30
      and k.team in (select fielder from acts union select coop from acts)),
  pairs as materialized (
    select a.id as activity, a.sort, a.a, v.e
    from acts a cross join lateral unnest(array[a.fielder, a.coop]) f(team) join evs v on v.team = f.team
    where private.activity_may_have(a.base, a.gender, v.n, v.base, v.gender, (v.e).sport is null)),
  -- Each Event once, with its first activity in the page's order.
  hits as materialized (
    select distinct on ((p.e).id) (p.e).id, p.activity, (p.e).event_date as day,
           private.start_minutes((p.e).start_time) as mins,
           (p.e).final_score is not null and (p.e).event_date = (select d from today) - 1 as last_final
    from pairs p
    where public.activity_has_event(p.a, p.e)
    order by (p.e).id, p.sort),
  cards as (
    select h.*, ec.card || jsonb_build_object('activity', h.activity) as card
    from hits h join private.event_cards(array(select id from hits)) ec on ec.id = h.id)
  select jsonb_build_object(
    'coming', coalesce((select jsonb_agg(c.card order by not c.last_final, c.day, c.mins nulls first, c.id)
                        from cards c where c.day >= (select d from today) or c.last_final), '[]'::jsonb),
    'past', coalesce((select jsonb_agg(c.card order by c.day desc, c.mins desc nulls last, c.id)
                      from cards c where c.day < (select d from today) and not c.last_final), '[]'::jsonb))
  from t
$$;

revoke execute on function public.school_feed(uuid) from public;
grant execute on function public.school_feed(uuid) to anon, authenticated;
