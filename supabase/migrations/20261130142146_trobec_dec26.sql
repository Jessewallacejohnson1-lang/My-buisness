-- "The Trobec's Express", Sat Dec 26: the ticket page (tickettailor.com/events/trobecsbusservice/2542539/select-date)
-- lists it, 6:00 to 8:30 PM, but the watch never wrote it (Jesse: "add", 2026-11-30). A copy of the Dec 23 ride,
-- three days later; shows from Nov 28 like the others (28 days ahead).
insert into public.club_events
select (jsonb_populate_record(null::public.club_events,
          to_jsonb(e) - 'source_uid' - 'moved_at' - 'moved_from' - 'cancelled_at' - 'rechecked_at' - 'checked_at'
          || jsonb_build_object(
               'id', gen_random_uuid(),
               'created_at', now(),
               'event_date', '2026-12-26',
               'end_at', e.end_at + interval '3 days',
               'shows_from', '2026-11-28'))).*
from public.club_events e
where e.id = 'f3b0351f-7955-4ffe-961d-b88ed75f7369'::uuid
  and not exists (select 1 from public.club_events x
                   where x.source_url = e.source_url and x.event_date = '2026-12-26' and x.status = 'approved');
