-- The signed-in Event calendar reads the 5-minute copy too (BP app launch-ready 15, fix 1; Jesse's pick, 2026-12-07).
-- With 5 people at once, Search took 6.7 s and the Event calendar 6.2 s: each signed-in read built every card again
-- (about 800, 2.6 s of the database each), and 100 at once would pass its 8 s limit. Now the copy holds every card the
-- calendar may show anyone, built for nobody, and whether a signed-out reader sees it (`for_all`). A signed-in read
-- takes the copy's cards that reader may see (`events_shown_to` less `events_hidden_by`, as the build asks) and puts
-- its own on top: Going and the heart, and the Going and heart counts, on the cards it is Going to or hearted; friends
-- Going on every card. The reader's own Events are built at once, so one just posted or called off shows as it is.
-- Everyone else's changes reach a signed-in reader within 5 minutes, as they reach a signed-out one.
--
--   private.town_calendar_events(now, by)  the Events the calendar may show anyone (by: only that neighbour's).
--   private.town_calendar_build(now)       as it was, over town_calendar_events: the answer while the copy is old.
--   private.town_calendar_copy             every such card, its Event, who posted it and `for_all`.
--   private.town_calendar_fresh(now)       whether the copy is this month's and under 10 minutes old.
--   private.town_calendar_copied()         the copy's rows.
--   public.get_town_calendar(now)          signed out the copy's `for_all` cards, signed in as above; else built.
--
-- Roll back: `drop function private.town_calendar_copied(); drop function private.town_calendar_fresh(timestamptz);
-- drop materialized view private.town_calendar_copy;`, then 20261207170347_calendar_signed_out_copy.sql from its
-- `create materialized view` to its end, less the `cron.schedule` (the job stays). town_calendar_build and
-- town_calendar_events may stay: the build gives the same cards.

create function private.town_calendar_events(p_now timestamptz, p_by uuid default null)
returns setof uuid
language sql
stable
security invoker
set search_path = ''
as $$
  select e.id
  from public.club_events e
  cross join (select date_trunc('month', (p_now at time zone 'America/Chicago')::date)::date as first_day) town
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
    and e.event_date < (town.first_day + interval '12 months')::date
    and (p_by is null or e.submitted_by = p_by)
$$;

create or replace function private.town_calendar_build(p_now timestamptz)
returns table (card jsonb)
language sql
stable
security invoker
set search_path = public
as $$
  with year as (
    select array(select private.town_calendar_events(p_now)) as ids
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

-- The copy's reader changes shape: the old one goes first, then the copy it reads.
drop function private.town_calendar_copied(timestamptz);
drop materialized view private.town_calendar_copy;

-- Built with no one signed in (the job has no auth.uid()), in the calendar's order.
create materialized view private.town_calendar_copy as
  with picked as materialized (
    select e.id, e.event_date, e.title, e.submitted_by
    from public.club_events e
    where e.id in (select private.town_calendar_events(now()))
  ),
  for_all as materialized (
    select s.id from private.events_shown_to(array(select p.id from picked p), now()) s(id)
  )
  select row_number() over (order by p.event_date, p.title, p.id) as ord,
         p.id, p.submitted_by, ec.card,
         p.id in (select f.id from for_all f) as for_all,
         date_trunc('month', (now() at time zone 'America/Chicago')::date)::date as first_day,
         now() as built_at
  from picked p
  join private.event_cards(array(select x.id from picked x)) ec on ec.id = p.id;
create unique index town_calendar_copy_ord_idx on private.town_calendar_copy (ord);
revoke all on private.town_calendar_copy from public, anon, authenticated;

-- Whether a read at p_now may take the copy: this month's, under 10 minutes old, and p_now is about now. An empty copy
-- is never fresh, so a database with no Events yet builds.
create function private.town_calendar_fresh(p_now timestamptz)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select abs(extract(epoch from p_now - now())) < 600
     and exists (select 1 from private.town_calendar_copy c
                 where c.first_day = date_trunc('month', (p_now at time zone 'America/Chicago')::date)::date
                   and c.built_at > now() - interval '10 minutes')
$$;
revoke execute on function private.town_calendar_fresh(timestamptz) from public;
grant execute on function private.town_calendar_fresh(timestamptz) to anon, authenticated;

create function private.town_calendar_copied()
returns table (ord bigint, id uuid, submitted_by uuid, card jsonb, for_all boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select c.ord, c.id, c.submitted_by, c.card, c.for_all from private.town_calendar_copy c
$$;
revoke execute on function private.town_calendar_copied() from public;
grant execute on function private.town_calendar_copied() to anon, authenticated;

create or replace function public.get_town_calendar(p_now timestamptz default now())
returns table (card jsonb)
language plpgsql
stable
security invoker
set search_path = public
as $$
begin
  if not private.town_calendar_fresh(p_now) then
    return query select b.card from private.town_calendar_build(p_now) b;
    return;
  end if;

  if auth.uid() is null then
    return query select c.card from private.town_calendar_copied() c where c.for_all order by c.ord;
    return;
  end if;

  return query
  with copied as materialized (
    select c.id, c.card from private.town_calendar_copied() c where c.submitted_by is distinct from auth.uid()
  ),
  -- The reader's own Events, built now.
  own as materialized (
    select o.id from private.town_calendar_events(p_now, auth.uid()) o(id)
  ),
  asked as (
    select array(select c.id from copied c union all select o.id from own o) as ids
  ),
  shown as materialized (
    select s.id from asked a, private.events_shown_to(a.ids, p_now) s(id)
    except
    select h.id from asked a, private.events_hidden_by(a.ids) h(id)
  ),
  -- Going or hearted: these cards take the reader's Going, heart and both counts.
  mine as materialized (
    select r.event_id as id from public.event_rsvps r where r.user_id = auth.uid()
    union
    select l.event_id from public.event_likes l where l.user_id = auth.uid()
  ),
  going as materialized (
    select g.event_id, g.n from private.card_going(array(select m.id from mine m)) g
  ),
  friends as materialized (
    select f.event_id, f.people, f.last_at from private.friends_going(array(select s.id from shown s)) f
  ),
  cards as (
    select c.id,
           c.card
           || case when m.id is null then '{}'::jsonb else jsonb_build_object(
                'going', exists (select 1 from public.event_rsvps r where r.event_id = c.id and r.user_id = auth.uid()),
                'hearted', exists (select 1 from public.event_likes l where l.event_id = c.id and l.user_id = auth.uid()),
                'going_count', coalesce(g.n, 0),
                'heart_count', private.heart_count(c.id)) end
           || case when f.event_id is null then '{}'::jsonb else jsonb_build_object(
                'friends_going', f.people,
                'friends_going_at', f.last_at) end as card
    from copied c
    join shown s on s.id = c.id
    left join mine m on m.id = c.id
    left join going g on g.event_id = c.id
    left join friends f on f.event_id = c.id
    union all
    select ec.id, ec.card
    from private.event_cards(array(select o.id from own o join shown s on s.id = o.id)) ec
  )
  select x.card from cards x
  order by (x.card->>'event_date')::date, x.card->>'title', x.id;
end
$$;
