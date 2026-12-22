-- A school's page opens in under a second (BP app school-feed 06; Jesse's yes at Check-in 1, 2026-12-21).
--
-- 1. The same match, faster. activity_has_event cleaned up every activity name of the school again for each
--    (activity, Event) pair: private.sport_base is ten regex replaces, and the two sub-selects ran it on every
--    activity row. team_activities now keeps each name's sport_base and sport_gender as stored columns, and the
--    function works each name out once. Measured on a copy of the live rows (2026-12-21): Sartell's match 240 ->
--    125 ms, and all 19 local schools' school_feed and team_page answers unchanged, byte for byte.
--    Stored columns don't follow a later change to private.sport_base or private.sport_gender: the migration
--    that changes either also runs `update public.team_activities set name = name`
--    (tests/school_feed.test.mjs checks every migration after this one).
-- 2. Pages. school_feed(p_team, p_cards, p_ids):
--    - no p_cards: the whole feed as before, every row a card (what older app builds read);
--    - p_cards n: every row in the same order, the first n (coming, then past) as cards, the rest as
--      {id, activity, event_date} for the app to fill as they come on screen;
--    - p_ids: {cards: [...]}, the cards of those Events that are approved, not called off, from 30 days back on, and
--      name one of the school's teams, with no match run again: the app already has each row's activity.
--    The one-argument function goes, so a call with p_team alone reaches exactly one function.
-- Copied from 20261219030451_meets_every_school.sql (activity_has_event, school_feed), the newest that makes them.

alter table public.team_activities
  add column sport_base text generated always as (private.sport_base(name)) stored,
  add column sport_gender text generated always as (private.sport_gender(name)) stored;

CREATE OR REPLACE FUNCTION public.activity_has_event(a team_activities, e club_events)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select x.n is not null
    and (coalesce(a.fielded_by, a.team_id) = any(x.teams) or a.coop = any(x.teams))
    and (x.nb = y.ab
         or (e.sport is null and x.nb <> '' and ' ' || y.ab || ' ' like '% ' || x.nb || ' %'
             and not exists (select 1 from public.team_activities r
                             where r.team_id = a.team_id and r.sport_base = x.nb))
         or (e.sport is null and x.n like '%/%'
             and y.ab in (select private.sport_base(p) from unnest(string_to_array(x.n, '/')) p)))
    and case
      when x.ng is not null
        then coalesce(y.ag, x.ng) = x.ng
      else y.ag is not distinct from (
        select r.sport_gender from public.team_activities r
        where r.team_id = coalesce(a.fielded_by, a.team_id) and r.fielded_by is null
          and r.sport_base = x.nb
        order by r.sport_gender is not null,
                 lower(r.name) not like x.nb || '%', r.sort
        limit 1)
    end
    and private.activity_may_have(y.ab, y.ag, x.n, x.nb, x.ng, e.sport is null)
  -- offset 0 keeps each name worked out once: pulled up, every mention of x.nb would run sport_base again.
  from (select z.n, private.sport_base(z.n) as nb, private.sport_gender(z.n) as ng, z.teams
        from (select coalesce(e.sport, e.activity_name) as n,
                     array_append(coalesce(e.team_ids, '{}'), e.activity_team) || coalesce(e.meet_teams, '{}') as teams) z
        offset 0) x,
       (select private.sport_base(a.name) as ab, private.sport_gender(a.name) as ag offset 0) y
$function$;

drop function public.school_feed(uuid);

create function public.school_feed(p_team uuid, p_cards integer default null, p_ids uuid[] default null)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with today as (select (now() at time zone 'America/Chicago')::date as d),
  t as (select * from public.teams where uuid = p_team and local),
  acts as materialized (
    select a, a.id, a.sort, coalesce(a.fielded_by, a.team_id) as fielder, a.coop,
           private.sport_base(a.name) as base, private.sport_gender(a.name) as gender
    from t join public.team_activities a on a.team_id = t.id),
  -- team_page's own pick, from 30 days back; asked by id, only those.
  evs as materialized (
    select e, k.team, x.n, private.sport_base(x.n) as base, private.sport_gender(x.n) as gender
    from public.club_events e,
         lateral (select coalesce(e.sport, e.activity_name) as n) x,
         lateral (select distinct unnest((array_append(coalesce(e.team_ids, '{}'), e.activity_team) || coalesce(e.meet_teams, '{}'))) as team) k
    where e.status = 'approved' and e.cancelled_at is null
      and e.event_date >= (select d from today) - 30
      and (p_ids is null or e.id = any (p_ids))
      and k.team in (select fielder from acts union select coop from acts)),
  pairs as materialized (
    select a.id as activity, a.sort, a.a, v.e
    from acts a cross join lateral unnest(array[a.fielder, a.coop]) f(team) join evs v on v.team = f.team
    where p_ids is null
      and private.activity_may_have(a.base, a.gender, v.n, v.base, v.gender, (v.e).sport is null)),
  -- Each Event once, with its first activity in the page's order.
  hits as materialized (
    select distinct on ((p.e).id) (p.e).id, p.activity, (p.e).event_date as day,
           private.start_minutes((p.e).start_time) as mins,
           (p.e).final_score is not null and (p.e).event_date = (select d from today) - 1 as last_final
    from pairs p
    where public.activity_has_event(p.a, p.e)
    order by (p.e).id, p.sort),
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
      (select jsonb_agg(ec.card) from private.event_cards(array(select distinct (v.e).id from evs v)) ec), '[]'::jsonb))
    else jsonb_build_object(
      'coming', coalesce((select jsonb_agg(c.card order by c.pos) from cards c where c.coming), '[]'::jsonb),
      'past', coalesce((select jsonb_agg(c.card order by c.pos) from cards c where not c.coming), '[]'::jsonb)) end
  from t
$function$;

revoke execute on function public.school_feed(uuid, integer, uuid[]) from public;
grant execute on function public.school_feed(uuid, integer, uuid[]) to anon, authenticated;
