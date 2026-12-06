-- A show that runs many days stays on the Event calendar while it is on (BP app data-audit 08, APP-03; Jesse's yes,
-- 2026-12-05). The calendar read Events from the 1st of this month by their first day, so a show that opened Oct 28 and
-- runs to Dec 14 was nowhere in December. Now it also reads one that began before the 1st and whose last day is on or
-- after it; the app puts it in each day's "Still on" row. Every other card the same.

-- 20261130040246_who_may_see_an_event.sql's get_town_calendar, with that one line.
create or replace function public.get_town_calendar(p_now timestamptz default now())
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
