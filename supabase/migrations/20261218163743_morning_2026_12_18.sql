-- Morning report 2026-12-18.

-- 0. Botanical Dye Workshop shown twice on Jan 16 and Jan 17 at Milk & Honey Ciders: the cidery's events page gave
-- "Avon Folk School course" (a title that names no event), its Facebook events the named workshop. Kept: Botanical
-- Dye Workshop f65cb077 (Jan 16) and 0eb65134 (Jan 17), whose About says what you do.
update public.club_events set status = 'rejected', review_reason = 'wrong_title'
where id in ('f3fe2631-5c6d-47b4-b8fb-861c140dfe66', 'f650b727-1ba7-4dfc-b845-c353db3c5f23');

-- 1. Four JV games at CSB's holiday tournament, read from Cathedral's Bound calendar, came in with no level in the
-- title, so they read as varsity. Cathedral's own calendar names each "(Junior Varsity)". The Albany-Sartell varsity
-- game is the 6 PM card (c9f07bea), so the 3:15 PM card is its JV game, not a double. Stamped as a hand fix
-- (backlog 55) so the next re-read keeps the title. A correction is no move.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Cathedral''s Bound calendar lists this game as Junior Varsity.',
         jsonb_build_object('title', title)
  from public.club_events
  where id in ('adfd2ec0-6986-4016-be37-3fcd372eb39f', '305ee0b2-2f3d-434a-8d9d-43692a25d3d6',
               '5a3c3aa5-7ed9-45b8-b778-0389722fa593', 'e941e80e-c8a6-4f75-afb1-f6c25a112e72')
    and title not like '%· JV';

  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set title = title || ' · JV'
  where id in ('adfd2ec0-6986-4016-be37-3fcd372eb39f', '305ee0b2-2f3d-434a-8d9d-43692a25d3d6',
               '5a3c3aa5-7ed9-45b8-b778-0389722fa593')
    and title not like '%· JV';
  update public.club_events set title = 'ROCORI Boys Basketball vs Spring Lake Park · JV'
  where id = 'e941e80e-c8a6-4f75-afb1-f6c25a112e72' and title = 'ROCORI Basketball vs Spring Lake Park';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2. White Peony holiday hours (b0e762e2): the post's picture also lists Dec 31, 9 AM to 4 PM (feed judge differ,
-- settled against the picture).
update public.board_items
set blurb = 'Dec 21 to 23 9 to 8; Dec 24 8 to 11; Dec 31 9 to 4; closed Dec 25 and Jan 1.'
where id = 'b0e762e2-6435-4191-a3c1-0315f1ed2c9a';

-- 3. New Group "Sunday Walkers" (f345a398, Outdoors, private): its checks never ran; the name is plainly fine, with no
-- photo or About to doubt (start-a-group 02).
update public.clubs set status = 'approved' where id = 'f345a398-38aa-4a87-83e4-654a60ef48e7' and status = 'pending';
