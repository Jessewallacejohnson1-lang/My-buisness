-- BP app town-feed 104; Jesse's yes 2026-12-28 ("Yes, do both"), two agents' checks agreed on each.
-- 1. Run Beer Repeat's Jan 14 and Feb 11 runs are at Bad Habit Brewing. The club gives no place on Facebook, but each
--    run's picture is that night's brewery's logo: right on all 4 past runs whose place its words or Facebook gave
--    (Milk & Honey Sep 24, Pantown Aug 27, a distillery Oct 22, Starry Eyed Jun 25), and Bad Habit's on both of these.
--    The judgment keeps the fix when Saturday's re-read says "St. Cloud" again (listed_for_writer's judge_was).
-- Back: set location = 'St. Cloud', place_entry_id, lat and lng = null on the two ids, and delete their two judgments.
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: its Facebook picture is Bad Habit Brewing''s logo, the club''s way to name that night''s brewery.', jsonb_build_object('location', location)
from public.club_events where id in ('06930699-aee2-45c9-8fb5-242b48920445', '73f0ce98-0cd5-4d7a-b2da-7361104e9150') and location = 'St. Cloud';
update public.club_events
   set location = 'Bad Habit Brewing', place_entry_id = 'bad-habit-brewing', lat = 45.56557, lng = -94.31863
 where id in ('06930699-aee2-45c9-8fb5-242b48920445', '73f0ce98-0cd5-4d7a-b2da-7361104e9150') and location = 'St. Cloud';

-- 2. Sacred Heart Parish in Sauk Rapids: the name its Events carry finds its registry entry, and so its logo.
insert into public.host_entries (name, entry_id) values ('Sacred Heart Church', 'sacred-heart-parish-sauk-rapids')
on conflict (name) do nothing;
update public.club_events set place_entry_id = 'sacred-heart-parish-sauk-rapids'
 where id = '5a07952d-504e-4de8-8340-41b83d7cf338' and place_entry_id is null;
