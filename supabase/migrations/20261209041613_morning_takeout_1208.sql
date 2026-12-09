-- Take-out, 2026-12-08 morning report. Jesse's standing yes (2026-10-29, 2026-11-03): doubles, junk and
-- misleading items come out without asking; he is told after.

-- Two copies of one thing.
update public.club_events set status = 'rejected', review_reason = 'other' where id in (
  '6dc5f620-9da2-4a95-96ab-a2392df3e88a', -- CSB Basketball vs Augsburg, Dec 9, no place, no About. Kept 53989e06 (Claire Lynch Hall).
  '5c44dc96-75f4-4491-98f5-4d31ee72371a', -- SJU Basketball vs Buena Vista, Dec 9 (social copy). Kept 4788222a (Sexton Arena, fuller About).
  'c8525e8f-9500-4b6f-9319-7fb17fd40c6f', -- CSB SJU live streams, Dec 9 to 13, one listing over the five days The House posted one by one. Kept fe73b5c8, c595d931, 9e896147, 25b210ad, 45c160a7.
  '0b3984ee-4347-4872-a517-783d27193edd', -- Men's hockey vs St. Olaf, Dec 10. Kept eadf00fa SJU Hockey vs St. Olaf (Herb Brooks National Hockey Center).
  '08ae5b35-417d-4b30-aa39-31194885a005', -- St. Olaf Hockey vs CSB, Dec 11, no About. Kept 9cef7a25 (St. Olaf Ice Arena).
  '6eb6dd1c-d8dc-4531-9e79-6746d9195ec8', -- Men's hockey at St. Olaf, Dec 12. Kept ac0e8d58 St. Olaf Hockey vs SJU (St. Olaf Ice Arena).
  '372b9256-eea9-4aa0-a99f-de1d02f6421b', -- CSB Hockey vs St. Olaf, Dec 12, no About. Kept 880f5380 (Ritsche Arena).
  'd296b717-3192-4605-88cd-59cb07e7af13', -- Men's basketball at Stevens Point, Dec 12. Kept 698f8ae4 UW-Stevens Point Basketball vs SJU (waiting on a logo).
  '0c77d513-74f2-4044-a62f-0dca42cd7d41', -- SJU Wrestling vs UW-Oshkosh, Feb 4. Kept e289c6ca (the dual moved from Dec 10, fuller About).
  '64f6837c-c25d-47c8-99a8-5aa8d853dfc3'  -- Student Holiday Dinner, Dec 10: a dining hall's meal for CSB students, not open to the town.
);

-- Titles that name the wrong game.
update public.club_events set status = 'rejected', review_reason = 'wrong_title' where id in (
  '7dbf61ab-8d36-4505-ba68-6460be00d16a', -- Men's basketball vs Collegeville, Dec 9: the Buena Vista game. Kept 4788222a.
  'be5e7cbf-8fc6-4a0b-b621-e5f8106705b0'  -- Men's basketball vs Stevens Point, Dec 13 at Collegeville: SJU plays Trine at Stevens Point. Kept ec2101f1 (waiting on a logo).
);

-- News.
update public.board_items set status = 'archived' where id in (
  'bcea02ad-2fcb-462f-b6e8-ab455123fbcd', -- Kindergarten enrollment Dec 15. Kept af0abeb1 Kindergarten sign-up Dec. 15 (shows to Dec 15).
  '8a79b404-9fc2-4f3c-8ba1-68a040620919', -- Zelen, MIAC Swimmer of Week, no About: the third Zelen story in three days. Kept 17de70aa, c230515b.
  'd2cb537f-091b-4c40-8ae1-fda19e7f0e99'  -- Closing early today at 5 PM (The Wandering Cow): about Dec 7 only, past.
);
