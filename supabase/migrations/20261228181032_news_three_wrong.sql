-- Three News found wrong in the first random 50 (BP app news 06).
-- Taken out (old): The county's vote closed at noon on Dec 28.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, old: The county''s vote closed at noon on Dec 28.', jsonb_build_object('status', status)
from public.board_items where id = '6b916279-9a7b-4dfe-82b3-397beae740a3';
update public.board_items set status = 'archived' where id = '6b916279-9a7b-4dfe-82b3-397beae740a3';
-- Taken out (old): A Top moments of 2026 recap told as new; soccer's No. 17 was October's.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, old: A Top moments of 2026 recap told as new; soccer''s No. 17 was October''s.', jsonb_build_object('status', status)
from public.board_items where id = 'e6d19ed0-1b8d-4ec0-a691-57261e48e6af';
update public.board_items set status = 'archived' where id = 'e6d19ed0-1b8d-4ec0-a691-57261e48e6af';
-- Fixed by hand (title, ends_on): Its page now says every deal runs through March 31, 2027.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: Its page now says every deal runs through March 31, 2027.', jsonb_build_object('title', title, 'ends_on', ends_on)
from public.board_items where id = '85cd6da3-6115-452c-8125-76c04a6990d8';
update public.board_items set title = 'Finken deals through March 31', ends_on = '2027-03-31' where id = '85cd6da3-6115-452c-8125-76c04a6990d8';
