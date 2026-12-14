-- BP app launch-ready 32, part 2: a signed-in Search asks the database for 2 reads, not 7.
--
-- The 25-person run after the town's files (launch-ready 15, 2026-12-11): every file answered under 1 s, but a
-- signed-in Search still sent 6 reads to the database, and they waited up to 20 s for a turn. Two of them become
-- files and one rides along with another:
--   activities_next  null names no teams: every local team's next days, so the town-files function keeps one file for
--                    everyone (an activity's answer is its own, whichever teams are asked with it). Search's Town and
--                    City tiles read the town-page files the function already keeps (the app; no change here).
--   get_town_calendar_mine  p_order: the reader's order (get_calendar_order) in the same answer, so the calendar is one
--                    read. It stays off by default: the app asks for it when its order is over 5 minutes old.
--
-- Roll back: 20261207210249_activities_next_copy.sql's activities_next; drop get_town_calendar_mine(timestamptz,
-- boolean) and remake 20261211120102_town_files.sql's.

create or replace function public.activities_next(p_teams text[])
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  -- An empty copy is never fresh, so a database with no games yet builds. No teams (null): every local team's.
  select case
    when exists (select 1 from private.activities_next_copy c
                 where c.day = (now() at time zone 'America/Chicago')::date
                   and c.built_at > now() - interval '10 minutes')
      then (select coalesce(jsonb_agg(c.item order by c.id), '[]'::jsonb)
            from private.activities_next_copy c where p_teams is null or c.team_id = any(p_teams))
    else private.activities_next_build(coalesce(p_teams, array(select t.id from public.teams t where t.local)))
  end
$$;

drop function public.get_town_calendar_mine(timestamptz);

-- A signed-in reader's calendar in parts (20261211120102_town_files.sql), and with p_order their order too: `order`,
-- get_calendar_order's rows as {id, points, fits}.
create function public.get_town_calendar_mine(p_now timestamptz default now(), p_order boolean default false)
returns jsonb
language sql
stable
security invoker
set search_path = public
as $$
  select case when auth.uid() is not null and private.town_calendar_fresh(p_now) then (
    select jsonb_build_object(
      'ids', coalesce(jsonb_agg(x.id order by (x.card->>'event_date')::date, x.card->>'title', x.id), '[]'::jsonb),
      'cards', coalesce(jsonb_object_agg(x.id, x.card || x.mine) filter (where not x.shared), '{}'::jsonb),
      'on', coalesce(jsonb_object_agg(x.id, x.mine) filter (where x.shared and x.mine <> '{}'::jsonb), '{}'::jsonb))
    || case when p_order then jsonb_build_object('order', (
         select coalesce(jsonb_agg(jsonb_build_object('id', o.id, 'points', o.points, 'fits', o.fits)), '[]'::jsonb)
         from public.get_calendar_order(p_now) o)) else '{}'::jsonb end
    from private.town_calendar_for_me(p_now) x) end
$$;
revoke execute on function public.get_town_calendar_mine(timestamptz, boolean) from public, anon;
grant execute on function public.get_town_calendar_mine(timestamptz, boolean) to authenticated;
