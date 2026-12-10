-- Take-out, 2026-12-09 (BP app come-back 04). Jesse's standing yes (2026-10-29, 2026-11-03): doubles come out
-- without asking; he is told after. Each is one game read from two schools' Bound calendars under the same Bound id
-- (the writer keys an Event by source and id, so the second school's copy made a second row). The copy taken out is
-- the one no read has touched since; the copy kept is the one each morning still reads.

update public.club_events set status = 'rejected', review_reason = 'other' where id in (
  '83bbcdba-5c78-4cb8-af23-56b97ca5af74', -- Boys Basketball vs Sartell · B-squad, Dec 11, at ROCORI High School Gym (last read Dec 7). Kept c59de9dc at Cold Spring Elementary CSE Gym, where both schools' calendars now put it.
  '84521fc1-3e5d-4eea-8a32-4cb40f49ea47', -- Central Lakes JV Conference Swim Meet, Feb 13, at Discovery Middle School Pool (last read Dec 4). Kept ad35e5e2 at the Tech High School pool, read today.
  '28005205-97de-4d52-ae20-3ee4f5919358'  -- Fergus Falls Nordic Skiing Invite, Jan 12, no About (last read Nov 11). Kept 60e8a4ce, read today.
);
