-- St. Joseph's Christmas tree collection, from KNSI's hidden list of towns (BP app area-news 17; Jesse's yes, 2026-12-31).
-- Fixed by hand (title, blurb, town, ends_on): Jesse, 2026-12-31 (area-news 17): KNSI's list gives St. Joseph its own dates, so it is St. Joseph's own News
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: Jesse, 2026-12-31 (area-news 17): KNSI''s list gives St. Joseph its own dates, so it is St. Joseph''s own News', jsonb_build_object('title', title, 'blurb', blurb, 'town', town, 'ends_on', ends_on)
from public.board_items where id = 'aea76ee7-c35b-4523-8cb5-f40de54570e3';
update public.board_items set title = 'Christmas tree pickup Jan 1 and Jan 8', blurb = 'Stand and decorations off, by the garbage cart by 6 AM. One free in the city program.', town = null, ends_on = '2027-01-08' where id = 'aea76ee7-c35b-4523-8cb5-f40de54570e3';
-- Put back by hand: Jesse, 2026-12-31 (area-news 17): KNSI's list gives St. Joseph its own dates, so it is St. Joseph's own News
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand, put back: Jesse, 2026-12-31 (area-news 17): KNSI''s list gives St. Joseph its own dates, so it is St. Joseph''s own News', jsonb_build_object('status', status)
from public.board_items where id = 'aea76ee7-c35b-4523-8cb5-f40de54570e3';
update public.board_items set status = 'published' where id = 'aea76ee7-c35b-4523-8cb5-f40de54570e3';
-- A held News counts from when it goes up.
update public.board_items set published_at = now() where id = 'aea76ee7-c35b-4523-8cb5-f40de54570e3';
