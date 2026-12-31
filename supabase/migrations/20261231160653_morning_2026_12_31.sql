-- Morning report 2026-12-31: eight Events and five News taken out.
-- Taken out (other), kept fcdad5d0: The school's calendar lists one night twice, on Kennedy's own calendar and the District's: same school, day, 4 to 5:30 PM and grades; the copy kept has the About
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as fcdad5d0. By hand, other: The school''s calendar lists one night twice, on Kennedy''s own calendar and the District''s: same school, day, 4 to 5:30 PM and grades; the copy kept has the About', jsonb_build_object('status', status)
from public.club_events where id = '90bcde26-4630-4ce2-9903-85c155185d82';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '90bcde26-4630-4ce2-9903-85c155185d82';
-- Taken out (other), kept 9a56b03c: Bound lists the one section dance meet twice at Sartell on Feb 6; the copy kept has the 1 PM start and the gym
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 9a56b03c. By hand, other: Bound lists the one section dance meet twice at Sartell on Feb 6; the copy kept has the 1 PM start and the gym', jsonb_build_object('status', status)
from public.club_events where id = '97d38aae-380c-43fc-acec-5d9c8d9ce730';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '97d38aae-380c-43fc-acec-5d9c8d9ce730';
-- Taken out (other), kept f7f67341: One New Year's Eve at the brewery, 4 to 10 PM, on two cards; the copy kept names the music and the Bye, Felicia seltzer, and the taps have their own News
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as f7f67341. By hand, other: One New Year''s Eve at the brewery, 4 to 10 PM, on two cards; the copy kept names the music and the Bye, Felicia seltzer, and the taps have their own News', jsonb_build_object('status', status)
from public.club_events where id = '308ecf6a-4459-4876-8b7b-5b48cc16bcdf';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '308ecf6a-4459-4876-8b7b-5b48cc16bcdf';
-- Taken out (not_event): A school-day showing for Kennedy's grades 3 to 8, not a night out for neighbours, with 'Apollo grades 3-8' as its place; the public shows, Jan 8 at 7 PM and Jan 9 at 3 PM, are listed as High School Musical Jr.
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, not_event: A school-day showing for Kennedy''s grades 3 to 8, not a night out for neighbours, with ''Apollo grades 3-8'' as its place; the public shows, Jan 8 at 7 PM and Jan 9 at 3 PM, are listed as High School Musical Jr.', jsonb_build_object('status', status)
from public.club_events where id = 'd13616c2-4743-48d0-a5e0-0b263696f221';
update public.club_events set status = 'rejected', review_reason = 'not_event' where id = 'd13616c2-4743-48d0-a5e0-0b263696f221';
-- Taken out (wrong): The club's site still wears its Dec 24 weather notice, 'closing early today'; no weather alert today and 34 degrees
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, wrong: The club''s site still wears its Dec 24 weather notice, ''closing early today''; no weather alert today and 34 degrees', jsonb_build_object('status', status)
from public.board_items where id = 'e177732c-6580-49fb-9053-cc2953c22bcc';
update public.board_items set status = 'archived' where id = 'e177732c-6580-49fb-9053-cc2953c22bcc';
-- Taken out (double), kept 0fb2c078: The week's hours already say Jan 1, 8 to 1
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 0fb2c078. By hand, double: The week''s hours already say Jan 1, 8 to 1', jsonb_build_object('status', status)
from public.board_items where id = 'a58fec93-0307-4c63-b98a-13bce943cf5b';
update public.board_items set status = 'archived' where id = 'a58fec93-0307-4c63-b98a-13bce943cf5b';
-- Taken out (double), kept a87c1758: The newer News says the same Jan 1 hours, 12 to 10
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as a87c1758. By hand, double: The newer News says the same Jan 1 hours, 12 to 10', jsonb_build_object('status', status)
from public.board_items where id = '84e4415e-e0ff-42ca-a7a3-27e802764cd5';
update public.board_items set status = 'archived' where id = '84e4415e-e0ff-42ca-a7a3-27e802764cd5';
-- Taken out (double), kept 161c6d50: The same Dec 31 and Jan 1 hours, among days that have passed
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 161c6d50. By hand, double: The same Dec 31 and Jan 1 hours, among days that have passed', jsonb_build_object('status', status)
from public.board_items where id = 'b0e762e2-6435-4191-a3c1-0315f1ed2c9a';
update public.board_items set status = 'archived' where id = 'b0e762e2-6435-4191-a3c1-0315f1ed2c9a';
-- Taken out (old), kept d520ae2f: Feeney won the trophy on Dec 30; the finalist story is over
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as d520ae2f. By hand, old: Feeney won the trophy on Dec 30; the finalist story is over', jsonb_build_object('status', status)
from public.board_items where id = '5423972f-dce7-48ea-9ea4-85fe633ea954';
update public.board_items set status = 'archived' where id = '5423972f-dce7-48ea-9ea4-85fe633ea954';
-- Taken out (other): The church's calendar and its Dec 27 bulletin have only the 10 AM Mass on New Year's Day; Friday Social is back Jan 8
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, other: The church''s calendar and its Dec 27 bulletin have only the 10 AM Mass on New Year''s Day; Friday Social is back Jan 8', jsonb_build_object('status', status)
from public.club_events where id = '29551bfd-699f-4f4e-8a1d-418a05dee7a3';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '29551bfd-699f-4f4e-8a1d-418a05dee7a3';
-- Taken out (other), kept dba936ca: Bound lists the one section meet twice at the Brainerd pool on Feb 26; the copy kept has the 4:30 PM start
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as dba936ca. By hand, other: Bound lists the one section meet twice at the Brainerd pool on Feb 26; the copy kept has the 4:30 PM start', jsonb_build_object('status', status)
from public.club_events where id = '1f9f249c-778e-40a8-9c1a-4e3e7c3a4a0e';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '1f9f249c-778e-40a8-9c1a-4e3e7c3a4a0e';
-- Taken out (other), kept 446ba850: Bound lists the one section meet twice at the Brainerd pool on Feb 27; the copy kept has the 10 AM start
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 446ba850. By hand, other: Bound lists the one section meet twice at the Brainerd pool on Feb 27; the copy kept has the 10 AM start', jsonb_build_object('status', status)
from public.club_events where id = '698bf933-ea20-4677-95e7-7c70114a965c';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '698bf933-ea20-4677-95e7-7c70114a965c';
-- Taken out (other), kept 4171977f: Bound remade this meet under a new id, so the old copy says cancelled beside the live one
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 4171977f. By hand, other: Bound remade this meet under a new id, so the old copy says cancelled beside the live one', jsonb_build_object('status', status)
from public.club_events where id = '8003c108-4015-4ff1-a1c3-d08c4cf5b7aa';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '8003c108-4015-4ff1-a1c3-d08c4cf5b7aa';
