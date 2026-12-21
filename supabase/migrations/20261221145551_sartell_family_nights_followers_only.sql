-- BP app backlog 81 (Jesse, 2026-12-21: "event is available for people who follow the school"). Two Sartell family nights
-- only a school's own families can go to show to Sartell's followers, not the whole town: Family Trivia & Game Night
-- (Sartell Middle School, Jan 29), which the feed judge took out as not open, comes back that way, and Family Math
-- Night (Riverview, Jan 14, grades 1 to 5 and their families) goes followers only. Frosty Fun Family Night stays open:
-- it is for new preschool families too.
update public.club_events set followers_only = true, activity_team = 'sartell'
 where id in ('f6dd8cd9-9082-461e-b7e1-239ab67577e4', '017a3caa-d337-4cc3-a746-f5f096f077c9');
update public.club_events set status = 'approved', review_reason = null
 where id = 'f6dd8cd9-9082-461e-b7e1-239ab67577e4' and status = 'rejected';
