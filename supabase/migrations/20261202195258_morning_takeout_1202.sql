-- Take-out, 2026-12-02 morning report. Jesse's standing yes (2026-10-29, 2026-11-03): doubles, junk and
-- misleading items come out without asking; he is told after.

-- Two copies of one thing.
update public.club_events set status = 'rejected', review_reason = 'other' where id in (
  -- CSB Athletics' home hockey games came in a second time today from the campus calendar (my.csbsju.edu),
  -- same title, day, time and place as the gobennies.com copies listed since November. The older copies stay.
  'c92f2f02-1b25-490a-ae19-ebc3b3fae67b', -- CSB #15 Hockey vs St. Scholastica, Dec 5. Kept 57159ca1.
  '2256a395-3df3-4ec9-9cf1-3b0900826b8a', -- CSB #15 Hockey vs St. Olaf, Dec 12. Kept 880f5380.
  'fe8d08d4-e14d-4ff4-84fd-930814f944cc', -- CSB #15 Hockey vs UW-Superior, Jan 8. Kept e09fb5ed.
  '1d34578b-d2e5-4e6f-abdf-035da009455d', -- CSB #15 Hockey vs Bethel, Jan 15. Kept 8f5ef4b0.
  '9a8e3de9-b357-46ea-944f-5bf3ddb98eef', -- CSB #15 Hockey vs St. Catherine, Jan 22. Kept 5fde5311.
  '9c5a0d7b-77b0-434d-88dd-1e2a80df780e', -- CSB #15 Hockey vs Saint Mary's, Jan 29. Kept 2185f06a.
  '60d9f297-bc87-4fe6-930d-db61d9b585f0', -- CSB #15 Hockey vs Saint Mary's, Jan 30. Kept 71669ad8.
  '82fb27bf-b021-433c-8f51-6f253decc92f', -- CSB #15 Hockey vs Hamline, Feb 6. Kept 47fe470d.
  '0b7ad6e7-f8cc-46ab-8695-dbda7f7fbf6a', -- CSB #15 Hockey vs Gustavus Adolphus, Feb 13. Kept e49e032e.
  '86b8efd4-a7c0-4ffe-8f61-4103bb01c678', -- CSB #15 Hockey vs Augsburg: Senior Day, Feb 20. Kept 1acb4bd4.
  -- The bar's own list (laplayette.com/api/trpc/events.list) now has Karaoke on Dec 4 and DJ on Dec 11;
  -- the Nov 20 reading had them the other way round.
  'f292f9c6-510a-4e89-832b-1d6d1446bb7c', -- DJ Night, Dec 4. Kept bb3043ee Karaoke Night; its About moves to ba362cb1 below.
  '35024c88-438f-4950-8da0-a03e90b0487c', -- Karaoke Night, Dec 11. Kept ba362cb1 DJ Night.
  'e15561a3-94bf-4045-95b2-e5d7af4a6c4e', -- Cyber Monday hourly deals, Nov 30, "Online". Kept 68144c7a (the shop, fuller About).
  'c0f9c5a4-b7ba-42ac-9e5c-046fe43f7ff0', -- Fix-It Clinic: Auto Edition, Dec 1. Kept 8f09bc66 (fuller About, SJU Shop).
  -- Tournament days the MSHSL reader and Bound both list. The copy the Town sees (not followers only) stays.
  'af97eb38-e831-4396-922c-0df8f312957c', -- Cathedral Christmas Basketball Classic, Dec 29 12 PM, followers only, no About. Kept ff4f250b.
  '30b63781-3479-4a38-91d4-5c315b824b57', -- Cathedral Boys Hockey Tournament, Dec 30 9 AM, followers only, no About. Kept 2e964ee7.
  '08543354-a0d0-423f-bb08-277df3bf3c86', -- Irondale Girls Basketball Tournament, Dec 29 12 PM: the same tip-off as the game. Kept 8ab1543b; its About moves over below.
  'b37f40aa-d2aa-4d4d-aa2b-9ccadec71173'  -- Kennedy Kindergarten Enrollment Night, Jan 27 4 PM. Kept dba9a74d Kindergarten Registration Night.
);

-- Wrong day: the parish page has this session on Tuesday Jan 5, already listed as d212b4ea.
update public.club_events set status = 'rejected', review_reason = 'wrong_when'
  where id = '24c1ef11-1c02-4c19-bf7c-272ec6fefdc8'; -- OCIA Session #9, Jan 7

-- A 2nd-grade class's YMCA visit is not something a neighbour can go to.
update public.club_events set status = 'rejected', review_reason = 'not_event' where id in (
  '8f7ead47-690d-416e-806e-02fa5d3aa4e3', '7cdaaab0-7667-4cd0-828a-b9820d2936b5', '45057cfb-d7a6-4c3d-9150-21618f1f9964', -- Mrs. House
  'aba69465-c8dc-4866-b2cc-c314443ad704', '4db03ae2-f574-4e19-b606-7cfa3e2982b4', 'cb7521c5-1a9d-4b42-a10f-41e9e1c1d43f',
  '3efa4475-adfb-4e8f-a2cc-92a92977fbac', '3bb4ee48-e044-4250-8c0a-c33d283226ae', -- Ms. Kalla
  '5b0f3cc2-e969-4e01-82d1-6c4506205ba6'  -- Ms. Staska
);

-- The fuller Abouts move onto the copies kept.
update public.club_events set description = 'A DJ night at The La Playette, with music going from late evening until the bar closes.'
  where id = 'ba362cb1-6a69-40a0-b5e8-ad178b1bb7e0';
update public.club_events set description = 'A girls high school basketball tournament hosted at St. Cloud Apollo High School. Apollo''s MSHSL schedule lists it.'
  where id = '8ab1543b-1cae-4544-b78e-7e8e36f57483';

-- Junk News: a county legal notice with no About, linked to the county's home page.
update public.board_items set status = 'archived'
  where id = 'f256887f-5c8d-4aeb-afb1-40635a930aba'; -- Quorum at Justice Center Event
