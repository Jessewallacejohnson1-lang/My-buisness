-- Take-out, 2026-11-29 morning report: two copies of one thing, eight times.

update public.club_events set status = 'rejected', review_reason = 'other' where id in (
  'fb884075-cda4-4e1e-bfed-864a31f230c2', -- "Great River Chorale Concert", Dec 4 9 PM (the end time): the parish calendar repeats the Chorale's concert. Kept 73084a1e "Out of Darkness, Light" (Great River Chorale, 7:30 PM).
  'ae1d2d12-002e-4388-80e2-db4575c59c61', -- "Winter Walk", Dec 4 8 PM: the parish calendar repeats the festival (taken out once before, a56d78cf). Kept a3f94b84 "JoeTown WinterWalk Festival".
  '34c1b3c9-73c4-422d-9c60-9efd22955ed4', -- "SJU Basketball vs St. Olaf", Dec 5: second csbsju.edu listing of the game. Kept a061c501 (fuller About).
  '1dedd061-f8cd-4979-8219-34cc4fc34611', -- "Kid's Night Out", Dec 18 7 PM (the end time). Kept 16dd7ab8 (5 PM); its About moves over below.
  'd1bb8921-0bef-4adc-863b-2c82879f1d40', -- "Christmas Eve Mass St. John's Abbey Church", Dec 24 7 PM (the end time). Kept a25cd389 "Christmas Eve Mass" (5 PM).
  'cb85e384-2d8b-4a93-815b-c396163e3489', -- "Mass Church of St. Joseph", Dec 24 10:30 PM (the end time). Kept 73ae8928 "Christmas Eve Mass" (9 PM).
  '2cb245d2-5adb-4acd-9b78-890b531ff1c0', -- "Avon Folk School course", Jan 23: the cidery's listing of the leather class. Kept 3e5f9152 "Full-Day Leather Projects" (Avon Hills Folk School); its About moves over below.
  '0cfdb482-515b-4de4-a045-36f9e2ebaa19'  -- "SJU Football NCAA Playoff Game", Nov 28, no place. Kept 5cd5d801 "SJU Football vs Hanover" (Clemens Stadium).
);

-- The fuller Abouts move onto the copies kept.
update public.club_events set description = 'A kids'' night out at the Church of St. Joseph, so parents can have an evening to themselves while children spend it at the church.'
  where id = '16dd7ab8-6a47-4ae5-b79b-f6948ff2ef48';
update public.club_events set description = 'A full-day Leather Projects workshop from the Avon Folk School, held at Milk & Honey Ciders. You pre-select your project and leather color, then learn the traditional methods of cutting, hand-stitching and finishing leather goods. It goes beyond the basics, with a focus on precision, craftsmanship and problem-solving, so you leave with a finished piece you made yourself. Taught by Dan from Merchant Leather. New and experienced hand sewers are both welcome; register ahead.'
  where id = '3e5f9152-0314-42c8-894a-b868ecf06ced';
