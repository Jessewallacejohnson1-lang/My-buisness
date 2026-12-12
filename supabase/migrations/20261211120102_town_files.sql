-- BP app launch-ready 32: the reads that are the same for everyone, as files on Supabase's CDN.
--
-- The 25-person load test (launch-ready 15, 2026-12-10) ran the database out of room: 94 reads stopped at their time
-- limit, the calendar's most, and the smallest reads waited behind them. A signed-out calendar read takes 9 ms to
-- find its 710 cards and about 200 ms more to send its 1.5 MB. So the edge function town-files (supabase/functions/
-- town-files) sends Search's reads once as someone signed out, every 5 minutes, and keeps each answer as a file here;
-- the app reads a file in place of the database when files.json names that exact read (BlockParty/Backend/
-- TownFiles.swift). Nothing the database decides moves: a file is only what the database answered.

-- 1. A public bucket: anyone may read a file (they are answers anyone signed out gets); only the function's secret key
--    writes. JSON only, up to 10 MB (the calendar is 1.5 MB).
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('town-files', 'town-files', true, 10485760, array['application/json'])
on conflict (id) do nothing;

-- 2. The call that wakes the function, as private.wake_weather does (20261130033105_morning_job_risks.sql). A refusal
--    fails the job, so cron.job_run_details shows it.
create function private.wake_town_files()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_status int;
  v_body text;
begin
  perform extensions.http_set_curlopt('CURLOPT_TIMEOUT', '30');
  select r.status, r.content into v_status, v_body
  from extensions.http(('POST', 'https://lxdgwhvqjqmqliobwjpi.supabase.co/functions/v1/town-files',
    array[extensions.http_header('User-Agent', 'BlockPartyBot/1.0 (+https://blockpartystjoe.com)')],
    'application/json', '{}')::extensions.http_request) r;
  if v_status not between 200 and 299 then
    raise exception 'town-files answered %: %', v_status, left(v_body, 200);
  end if;
end;
$$;

revoke execute on function private.wake_town_files() from public;

-- 3. Every 5 minutes, a minute after the calendar's copy (town-calendar, */5) is made again, and away from the
--    other copies (activities-next at 2, feed-cards at 4).
select cron.schedule('town-files', '1-59/5 * * * *', $$select private.wake_town_files()$$);

-- 4. A signed-in reader's calendar in parts, so the cards everyone may see come from the file and only the reader's own
--    bits from here (launch-ready 32, step 3). private.town_calendar_for_me is the signed-in read of
--    20261208151536_calendar_school_games.sql's get_town_calendar, line for line, but answering each card's copy and the
--    reader's own bits (Going, hearts, both counts, friends Going) apart, and whether the copy's card is one everyone
--    may see (for_all: the one in the file). get_town_calendar puts them together as before.
create function private.town_calendar_for_me(p_now timestamptz)
returns table (id uuid, card jsonb, mine jsonb, shared boolean)
language sql
stable
security invoker
set search_path = public
as $$
  with copied as materialized (
    select c.id, c.card, c.for_all from private.town_calendar_copied() c where c.submitted_by is distinct from auth.uid()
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
    except
    select g.id from asked a, private.calendar_games_out(a.ids) g(id)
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
  )
  select c.id,
         c.card,
         case when m.id is null then '{}'::jsonb else jsonb_build_object(
           'going', exists (select 1 from public.event_rsvps r where r.event_id = c.id and r.user_id = auth.uid()),
           'hearted', exists (select 1 from public.event_likes l where l.event_id = c.id and l.user_id = auth.uid()),
           'going_count', coalesce(g.n, 0),
           'heart_count', private.heart_count(c.id)) end
         || case when f.event_id is null then '{}'::jsonb else jsonb_build_object(
           'friends_going', f.people,
           'friends_going_at', f.last_at) end,
         c.for_all
  from copied c
  join shown s on s.id = c.id
  left join mine m on m.id = c.id
  left join going g on g.event_id = c.id
  left join friends f on f.event_id = c.id
  union all
  select ec.id, ec.card, '{}'::jsonb, false
  from private.event_cards(array(select o.id from own o join shown s on s.id = o.id)) ec
$$;
revoke execute on function private.town_calendar_for_me(timestamptz) from public, anon;
grant execute on function private.town_calendar_for_me(timestamptz) to authenticated;

-- get_town_calendar: 20261208151536_calendar_school_games.sql's, its signed-in read now private.town_calendar_for_me.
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
  select x.card || x.mine from private.town_calendar_for_me(p_now) x
  order by (x.card->>'event_date')::date, x.card->>'title', x.id;
end
$$;

-- The same read for a signed-in reader who holds the file (the signed-out read, whose cards are the copy's for_all
-- ones): `ids` every card this reader sees, in the calendar's order; `cards` the whole card for each one not in the
-- file (their own, and those not everyone may see); `on` the reader's own bits to lay over a file's card. The app
-- puts them together, and reads get_town_calendar instead when the file lacks one of `ids` (it is a build behind)
-- or this answers null (the copy is over 10 minutes old, so every read is built now). Signed in only.
create function public.get_town_calendar_mine(p_now timestamptz default now())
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
    from private.town_calendar_for_me(p_now) x) end
$$;
revoke execute on function public.get_town_calendar_mine(timestamptz) from public, anon;
grant execute on function public.get_town_calendar_mine(timestamptz) to authenticated;
