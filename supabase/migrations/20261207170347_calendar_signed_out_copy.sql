-- The signed-out Event calendar is built once every 5 minutes (BP app town-feed 83; Jesse's yes, 2026-12-07). Each read
-- built every card again (about 800, 0.8 s of the database each), so 3 signed-out readers at once passed the 3 s limit
-- and timed out. Now a signed-out read takes the copy; a signed-in read still builds its own (its cards carry its Going,
-- hearts and saves). A new, changed, cancelled or taken-out Event reaches signed-out readers within 5 minutes.
--
--   private.town_calendar_build(now)  get_town_calendar's body as it was (20261205233817_calendar_still_on.sql).
--   private.town_calendar_copy        its cards for nobody, in order, refreshed by the 'town-calendar' job.
--   public.get_town_calendar(now)     signed out, the copy when it is this month's and under 10 minutes old; else built.
--
-- Roll back: `select cron.unschedule('town-calendar')`, then 20261205233817_calendar_still_on.sql's get_town_calendar,
-- then `drop function private.town_calendar_copied(timestamptz); drop materialized view private.town_calendar_copy;
-- drop function private.town_calendar_build(timestamptz)`.

create function private.town_calendar_build(p_now timestamptz)
returns table (card jsonb)
language sql
stable
security invoker
set search_path = public
as $$
  with town as (
    select date_trunc('month', (p_now at time zone 'America/Chicago')::date)::date as first_day
  ),
  year as (
    select array(
      select e.id
      from public.club_events e
      cross join town
      where e.status = 'approved'
        and e.kind = 'event'
        and e.event_date is not null
        and (e.submitted_by is not null or e.source_name is not null)
        -- Public only: no Group's post, nothing for followers or friends alone.
        and e.club_id is null
        and not coalesce(e.followers_only, false)
        and not coalesce(e.friends_only, false)
        and e.cancelled_at is null
        -- From the 1st, and a show that began before it and is still on (BP app data-audit 08): its last day is the one
        -- its end falls on, an end before 6 AM counting as the night before, as the app counts it.
        and (e.event_date >= town.first_day
             or (e.end_at at time zone 'America/Chicago' - interval '6 hours')::date >= town.first_day)
        and e.event_date < (town.first_day + interval '12 months')::date) as ids
  ),
  -- Who may see it (codebase-health-3 01), as the Town feed asks.
  picked as (
    select e.id, e.event_date, e.title
    from public.club_events e
    where e.id in (select s.id from year y, private.events_shown_to(y.ids, p_now) s(id)
                   except
                   select h.id from year y, private.events_hidden_by(y.ids) h(id))
  )
  -- The Event card, asked once for all of the rows.
  select ec.card
  from picked p
  join private.event_cards(array(select x.id from picked x)) ec on ec.id = p.id
  order by p.event_date, p.title, p.id
$$;

-- Built with no one signed in (the job has no auth.uid()), in the calendar's order.
create materialized view private.town_calendar_copy as
  select b.ord, b.card,
         date_trunc('month', (now() at time zone 'America/Chicago')::date)::date as first_day,
         now() as built_at
  from private.town_calendar_build(now()) with ordinality b(card, ord);
create unique index town_calendar_copy_ord_idx on private.town_calendar_copy (ord);
revoke all on private.town_calendar_copy from public, anon, authenticated;

-- The copy's cards for a signed-out read at p_now, or none when it is another month's or 10 minutes old.
create function private.town_calendar_copied(p_now timestamptz)
returns table (card jsonb)
language sql
stable
security definer
set search_path = ''
as $$
  select c.card
  from private.town_calendar_copy c
  where c.first_day = date_trunc('month', (p_now at time zone 'America/Chicago')::date)::date
    and c.built_at > now() - interval '10 minutes'
    and abs(extract(epoch from p_now - now())) < 600
  order by c.ord
$$;
revoke execute on function private.town_calendar_copied(timestamptz) from public;
grant execute on function private.town_calendar_copied(timestamptz) to anon, authenticated;

create or replace function public.get_town_calendar(p_now timestamptz default now())
returns table (card jsonb)
language plpgsql
stable
security invoker
set search_path = public
as $$
begin
  if auth.uid() is null then
    return query select c.card from private.town_calendar_copied(p_now) c;
    if found then return; end if;
  end if;
  return query select b.card from private.town_calendar_build(p_now) b;
end
$$;

select cron.schedule('town-calendar', '*/5 * * * *', $$refresh materialized view concurrently private.town_calendar_copy$$);
