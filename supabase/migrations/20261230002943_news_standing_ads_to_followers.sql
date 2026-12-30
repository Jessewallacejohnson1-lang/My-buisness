-- An ad that is true on any day reaches only its place's followers (Jesse, 2026-12-29): four live News go from level 2 to 1.

-- Fixed by hand (importance): an ad true on any day, so followers only: the website's standing banner for online orders
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: an ad true on any day, so followers only: the website''s standing banner for online orders', jsonb_build_object('importance', importance)
from public.board_items where id = '768c8ba8-845e-4f0a-bbb1-0f6eaff4c81f';
update public.board_items set importance = '1' where id = '768c8ba8-845e-4f0a-bbb1-0f6eaff4c81f';
-- Fixed by hand (importance): an ad true on any day, so followers only: the taproom can be booked on any day
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: an ad true on any day, so followers only: the taproom can be booked on any day', jsonb_build_object('importance', importance)
from public.board_items where id = '0a35a5ce-cacf-46b8-a1ad-290877102da5';
update public.board_items set importance = '1' where id = '0a35a5ce-cacf-46b8-a1ad-290877102da5';
-- Fixed by hand (importance): an ad true on any day, so followers only: the website's standing offer for new members, on every page of it
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: an ad true on any day, so followers only: the website''s standing offer for new members, on every page of it', jsonb_build_object('importance', importance)
from public.board_items where id = '005c6165-b5a3-4c00-abc9-ed4c7444f331';
update public.board_items set importance = '1' where id = '005c6165-b5a3-4c00-abc9-ed4c7444f331';
-- Fixed by hand (importance): an ad true on any day, so followers only: teas always on the menu
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: an ad true on any day, so followers only: teas always on the menu', jsonb_build_object('importance', importance)
from public.board_items where id = '4530b416-50fe-402e-ba12-13a8bfe8bdf0';
update public.board_items set importance = '1' where id = '4530b416-50fe-402e-ba12-13a8bfe8bdf0';
