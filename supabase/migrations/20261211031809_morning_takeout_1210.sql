-- Take-out, 2026-12-10 morning report. Jesse's standing yes (2026-10-29, 2026-11-03): doubles, junk and
-- misleading items come out without asking; he is told after.

-- Two copies of one thing.
update public.club_events set status = 'rejected', review_reason = 'other' where id in (
  '8b897c8f-da4d-4e9d-986d-e1c9970f6a73'  -- Holiday Concert, Dec 13, 3:30 PM, Escher Auditorium. Kept 85bf795d Joy of Winter: 50th Anniversary (the orchestra's own listing, fuller About).
);

-- News.
update public.board_items set status = 'archived' where id in (
  '00683b84-8166-42f0-822f-4437022fc78c', -- Legion hiring a club manager, apply by Dec 15. Kept 8cf58565 Legion Post 328 hiring a bar manager (shows to Dec 15).
  '992e0e13-a19e-441c-9cc7-3232f7376ec0', -- Operation Santa ends Dec 12. Kept 242f5806 USPS Operation Santa: adopt a letter (shows to Dec 12).
  'a49d99d4-871e-484b-8ca7-985310139fce'  -- Possible quorum at legislators meet: a county legal notice with no About, linked to the county's home page.
);
