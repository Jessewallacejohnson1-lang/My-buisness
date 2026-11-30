-- The Website button opens a page for people, not the data we read (BP app watch-every-place 51), Jesse's yes 2026-11-29.
-- The readers give these links from now on (fix/wep-60-map-spots); this mends the rows already live.
update public.club_events set source_url = 'https://laplayette.com/'
 where source_url = 'https://laplayette.com/api/trpc/events.list';
update public.club_events
   set source_url = 'https://www.tix.com/ticket-sales/granitecity/6478/event/' || split_part(source_uid, ':', 2)
 where source_url = 'https://www.tix.com/api_ots/onlinesales/events/organization/6478' and source_uid like 'tix:%';
