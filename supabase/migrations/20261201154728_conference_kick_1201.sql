-- The Dec 1 morning called off Cathedral's "Conference Kick" (Dec 17), though Bound still lists it: Bound also posts the
-- meet as "Granite Ridge" under another id, and the reader kept that one, which became a new pending row (BP app
-- data-audit 05; the reader and writer fix in this branch keeps the listed copy). Conference Kick is back on; the copy goes.

update public.club_events set cancelled_at = null
  where id = '65558a78-40a9-466d-840e-92b6217339cb'; -- Conference Kick (Cathedral), Dec 17

update public.club_events set status = 'rejected', review_reason = 'other'
  where id = '4e0074eb-1d17-4fab-a79f-00cfb55524b2'; -- Granite Ridge Dance, the same meet; kept 65558a78
