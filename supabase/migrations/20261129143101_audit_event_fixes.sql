-- Data audit 2026-11-29, Events (BP app docs/plans/data-audit/issues/01-event-fixes.md). Waits for Jesse's yes.
--   1. listed_for_writer from 20261124042247_older_group_faults.sql, now with each Event's own source_url and price:
--      write_judged keeps an Event's web page and price when the same host's Facebook post re-reads it (EV-01).
--   2. EV-01: six Monastery retreat dates got the Sisters' Facebook link from a re-read, so signups.py had no own page left
--      to read and opened them; 20261129135047 closed them again but left the link, so the next morning finish would open
--      them again. Back to the page each series' first date has.
--   3. EV-08: five Events at a Place the app has, under a name the registry now answers to (aka lines).
--   4. EV-07: one concert's three performances, one title under 40 characters (the Event of the day poster's two lines).
-- Corrections, no moves: the moved trigger stays off.
--
-- Roll back: 1. run listed_for_writer from 20261124042247 again; 2. set source_url back to the Facebook link in each
-- comment; 3. set place_entry_id null; 4. set the title back to 'Christmas with Saint Ben''s & Saint John''s'.

-- 1.
create or replace function public.listed_for_writer()
returns jsonb
language sql
stable
set search_path = ''
as $$
  select coalesce(jsonb_agg(to_jsonb(x)), '[]'::jsonb)
  from (
    select e.id, e.status, e.title, e.event_date, e.start_time, e.end_at, e.all_day, e.location,
           e.source_name, e.source_uid, e.source_url, e.price, e.category, e.shows_from, e.review_reason, e.cancelled_at,
           e.signups_closed_by,
           e.club_id is null and e.submitted_by is null as found,
           coalesce((select jsonb_agg(jsonb_build_object('source_name', m.source_name,
             'source_url', m.source_url, 'source_uid', m.source_uid, 'trust', m.trust, 'sure', m.sure))
             from public.event_mentions m where m.event_id = e.id), '[]'::jsonb) as mentions
    from public.club_events e
    where e.kind = 'event' and (e.event_date >= (now() at time zone 'America/Chicago')::date - 1
      or (e.end_at at time zone 'America/Chicago')::date >= (now() at time zone 'America/Chicago')::date)
      and (e.club_id is null
           or exists (select 1 from public.clubs c where c.id = e.club_id and c.status = 'approved' and not c.private))
  ) x;
$$;

do $$
begin
  alter table public.club_events disable trigger club_events_moved;

  -- 2.
  update public.club_events set source_url = 'https://sbm.osb.org/event/the-ladder-of-divine-graces/2026-11-30/'
   where id in ('a0ac16ed-ea10-4578-98b4-08baaee6491c',    -- Dec 7
                '69572705-f727-4cfe-9ac8-231c5bb67948',    -- Dec 14
                '424ce4a4-5547-444c-9dee-9da80b16e538')    -- Dec 21
     and source_url = 'https://www.facebook.com/events/27731447486495261/';
  update public.club_events set source_url = 'https://sbm.osb.org/event/advent-sacred-pause-virtual/2026-12-02/'
   where id in ('cb01fb87-3481-426b-be65-807b8f19c40b',    -- Dec 9
                'a7f1ccbd-8438-44c9-b26d-c1393e672099',    -- Dec 16
                '0a6ec453-3462-458c-8a24-399078244f4a')    -- Dec 23
     and source_url = 'https://www.facebook.com/events/1682937032819695/';

  -- 3.
  update public.club_events set place_entry_id = 'joseph-market-meat-st'
   where id = '9a628573-0bc1-4c4a-b970-df0fd3a13d40' and place_entry_id is null;   -- Holiday Sausage Sampling, Dec 4
  update public.club_events set place_entry_id = 'st-benedicts-art-heritage'
   where id = 'd62ba654-9737-468c-8b43-ec49fadf0a74' and place_entry_id is null;   -- Harp Ensemble, Dec 4
  update public.club_events set place_entry_id = 'rolling-ridge-wedding-event-center'
   where id = '33e0eb6f-5eae-4c88-bb89-c5d013c887f8' and place_entry_id is null;   -- December Second Sunday, Dec 13
  update public.club_events set place_entry_id = 'golden-hour-tanning'
   where id in ('b17b9218-4923-45bf-afef-642d5e052dc6',    -- Craniosacral Therapy, Level 1, Jan 23
                'c59e0b2f-6bbf-4059-81c5-6a39a2ee04aa')    -- Craniosacral Therapy, Part 2, Jan 24
     and place_entry_id is null;

  -- 4.
  update public.club_events set title = 'Christmas with St. Ben''s & St. John''s'
   where id in ('4780b81d-aa6f-4770-85db-717ed0da00c7',    -- Dec 4, 7:30 PM, Great Hall
                'd1fd4802-67b6-4798-b3bb-31ea548aab57',    -- Dec 5, 2 PM, Great Hall
                '7447b820-147d-4c1d-b48b-4575c82972f6')    -- Dec 5, 8 PM, Saint Michael
     and title = 'Christmas with Saint Ben''s & Saint John''s';

  alter table public.club_events enable trigger club_events_moved;
end $$;
