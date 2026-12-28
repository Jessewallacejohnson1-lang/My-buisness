-- Morning report 2026-12-28: five News and four church dates taken out, a pizza night's hours, and the Community story checks' record.
-- Taken out (double), kept 540daa0e: St. Cloud LIVE's copy of the Walter Camp award; the Johnnies' own News of it still shows
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 540daa0e. By hand, double: St. Cloud LIVE''s copy of the Walter Camp award; the Johnnies'' own News of it still shows', jsonb_build_object('status', status)
from public.board_items where id = '7a9804f4-e12d-43f7-b162-d04b419d3a92';
update public.board_items set status = 'archived' where id = '7a9804f4-e12d-43f7-b162-d04b419d3a92';
-- Taken out (double), kept 2f79385f: The same weekly award as the News of Dec 21; its title made a weekly honour a season one
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 2f79385f. By hand, double: The same weekly award as the News of Dec 21; its title made a weekly honour a season one', jsonb_build_object('status', status)
from public.board_items where id = 'fdc3faf0-e601-448d-bc94-d25d3b342ac6';
update public.board_items set status = 'archived' where id = 'fdc3faf0-e601-448d-bc94-d25d3b342ac6';
-- Taken out (old): A Top moments of 2026 recap told as new; the quarterfinal was Dec 12 and they lost it
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, old: A Top moments of 2026 recap told as new; the quarterfinal was Dec 12 and they lost it', jsonb_build_object('status', status)
from public.board_items where id = '7f006b8b-1940-4d77-8a4d-870424ea594f';
update public.board_items set status = 'archived' where id = '7f006b8b-1940-4d77-8a4d-870424ea594f';
-- Taken out (old): A Top moments of 2026 recap told as new; that regional was last season's
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, old: A Top moments of 2026 recap told as new; that regional was last season''s', jsonb_build_object('status', status)
from public.board_items where id = '10afc84a-5f19-412c-949f-c915c5d7b5a0';
update public.board_items set status = 'archived' where id = '10afc84a-5f19-412c-949f-c915c5d7b5a0';
-- Taken out (old): A Top moments of 2026 recap; the All-America honour was News on Nov 22
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, old: A Top moments of 2026 recap; the All-America honour was News on Nov 22', jsonb_build_object('status', status)
from public.board_items where id = 'd83c0449-15bb-4595-9932-5ab6cbc5a3f4';
update public.board_items set status = 'archived' where id = 'd83c0449-15bb-4595-9932-5ab6cbc5a3f4';
-- no Community stories today
insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split) values
  ('community-stories', '5b3f09df-6a3a-4a4a-95af-e42205d65283', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'b1ecbdbd-242b-4dbd-8744-ff6f0f3bbe53', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '7a9804f4-e12d-43f7-b162-d04b419d3a92', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('community-stories', 'bb42e212-0995-440c-93d7-67d933014232', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'd83c0449-15bb-4595-9932-5ab6cbc5a3f4', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('community-stories', '85ec0fbf-3212-45dd-bfed-40b91890fa1e', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '10afc84a-5f19-412c-949f-c915c5d7b5a0', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('community-stories', '88500526-e8f6-4913-87e3-80732c742662', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '502b4c60-2e71-4a3d-abb1-40a54b2ce84a', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '7f006b8b-1940-4d77-8a4d-870424ea594f', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('community-stories', 'e6d19ed0-1b8d-4ec0-a691-57261e48e6af', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '66631404-e28b-4b1e-bc83-268dbe812e37', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '27d84887-a822-4bd1-a9bf-4788239fbe10', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'e2501585-e93b-43d3-affe-c1716e55c8b4', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1801675371960373', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1924190456375677', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-122210532812472190', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1627939829354247', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1208754158208304', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1679819417273380', 'both', '[false, true]'::jsonb, 0, 'false', true),
  ('community-stories', 'post-1666597232168648', 'both', '[false, false]'::jsonb, 0, 'false', false);
-- Taken out (other): The church took this date off its calendar for the holiday: its page is gone (404), the weeks around it still open
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, other: The church took this date off its calendar for the holiday: its page is gone (404), the weeks around it still open', jsonb_build_object('status', status)
from public.club_events where id = '14afddfd-939a-41be-be34-eb799c74f0cd';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '14afddfd-939a-41be-be34-eb799c74f0cd';
-- Taken out (other): The church took this date off its calendar for the holiday: its page is gone (404), the weeks around it still open
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, other: The church took this date off its calendar for the holiday: its page is gone (404), the weeks around it still open', jsonb_build_object('status', status)
from public.club_events where id = '99fd6690-26ac-49d7-a8fb-77414234d8e1';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '99fd6690-26ac-49d7-a8fb-77414234d8e1';
-- Taken out (other): The church took this date off its calendar for the holiday: its page is gone (404), the weeks around it still open
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, other: The church took this date off its calendar for the holiday: its page is gone (404), the weeks around it still open', jsonb_build_object('status', status)
from public.club_events where id = '9d5eae81-5e14-4586-9715-923eb547be78';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '9d5eae81-5e14-4586-9715-923eb547be78';
-- Taken out (other): The church took this date off its calendar for the holiday: its page is gone (404), the weeks around it still open; New Year's Day has the 10 AM Mass
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, other: The church took this date off its calendar for the holiday: its page is gone (404), the weeks around it still open; New Year''s Day has the 10 AM Mass', jsonb_build_object('status', status)
from public.club_events where id = 'c3f4fb2d-c4bb-44ff-9cae-bab5eaf74820';
update public.club_events set status = 'rejected', review_reason = 'other' where id = 'c3f4fb2d-c4bb-44ff-9cae-bab5eaf74820';
-- Fixed by hand (start_time, end_at, all_day): The bakery's own site: Mon, Pizza Only 5pm-8pm
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The bakery''s own site: Mon, Pizza Only 5pm-8pm', jsonb_build_object('start_time', start_time, 'end_at', end_at, 'all_day', all_day)
  from public.club_events where id = '69d1418e-5970-499b-a7e8-dfcf1d670e7a';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set start_time = '5 PM', end_at = '2026-12-28 20:00:00-06', all_day = 'false' where id = '69d1418e-5970-499b-a7e8-dfcf1d670e7a';
  alter table public.club_events enable trigger club_events_moved;
end $$;
