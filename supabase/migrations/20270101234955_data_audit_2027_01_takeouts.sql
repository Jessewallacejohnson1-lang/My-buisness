-- Data audit of 2027-01-01 (BP app data-audit-2027-01): four doubled Events and two News that mislead, each agreed by two
-- separate agent checks (Jesse's standing yes on take-outs, 2026-10-29).

-- Taken out (other), kept 11dd1a42: one puzzle race, Jan 24 at 11 AM at Sal's: the City's catalog and its Facebook event; the copy kept has the place
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 11dd1a42. By hand, other: one puzzle race, Jan 24 at 11 AM at Sal''s: the City''s catalog and its Facebook event; the copy kept has the place', jsonb_build_object('status', status)
from public.club_events where id = 'd48b2608-3637-4b7c-a539-df13bdf7cacb';
update public.club_events set status = 'rejected', review_reason = 'other' where id = 'd48b2608-3637-4b7c-a539-df13bdf7cacb';

-- Taken out (other), kept 5ca1a1d3: the four Mondays of the climbing class each have their own Event; this copy ran Feb 1 to 22 over them
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 5ca1a1d3. By hand, other: the four Mondays of the climbing class each have their own Event; this copy ran Feb 1 to 22 over them', jsonb_build_object('status', status)
from public.club_events where id = 'b66ee43f-36bc-46d4-9c56-9f737041de9a';
update public.club_events set status = 'rejected', review_reason = 'other' where id = 'b66ee43f-36bc-46d4-9c56-9f737041de9a';

-- Taken out (wrong_when), kept 5f0c19d8: the City's catalog has one hike, Friday Feb 26
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 5f0c19d8. By hand, wrong_when: the City''s catalog has one hike, Friday Feb 26', jsonb_build_object('status', status)
from public.club_events where id = '1cd5563c-1f55-4061-9398-4bdccecce0f4';
update public.club_events set status = 'rejected', review_reason = 'wrong_when' where id = '1cd5563c-1f55-4061-9398-4bdccecce0f4';

-- Taken out (other), kept 40b40895, its About moved there: the Folk School has one origami class on Feb 6, 8 to 11 AM; the cidery's listing is a save-the-date
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 40b40895. By hand, other: the Folk School has one origami class on Feb 6, 8 to 11 AM; the cidery''s listing is a save-the-date', jsonb_build_object('status', status)
from public.club_events where id = 'dd1d73b0-ccc6-4929-8224-f2cc8995a896';
update public.club_events k set description = o.description from public.club_events o where k.id = '40b40895-83d8-4a26-b150-cd36ab1dbe34' and o.id = 'dd1d73b0-ccc6-4929-8224-f2cc8995a896';
update public.club_events set status = 'rejected', review_reason = 'other' where id = 'dd1d73b0-ccc6-4929-8224-f2cc8995a896';

-- Taken out (wrong): Neighbors Route 75 closes for good on Sunday Jan 3, before the next Thursday
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, wrong: Neighbors Route 75 closes for good on Sunday Jan 3, before the next Thursday', jsonb_build_object('status', status)
from public.board_items where id = '6de66c02-f59d-4194-a1b4-972022ea88af';
update public.board_items set status = 'archived' where id = '6de66c02-f59d-4194-a1b4-972022ea88af';

-- Taken out (old): a school newsletter dated Dec 17 that showed as new on Jan 1
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, old: a school newsletter dated Dec 17 that showed as new on Jan 1', jsonb_build_object('status', status)
from public.board_items where id = '23e1137f-46ea-4aff-b9b4-5ffa378de1e5';
update public.board_items set status = 'archived' where id = '23e1137f-46ea-4aff-b9b4-5ffa378de1e5';

insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split) values
  ('data-audit', 'EV-01', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'EV-02', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'EV-03', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'EV-04', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'EV-05', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'EV-06', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'EV-07', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'EV-08', 'both', '[true, false]'::jsonb, 0, 'false', true),
  ('data-audit', 'EV-09', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'EV-10', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'EV-11', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'EV-12', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'EV-13', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'EV-14', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'EV-15', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'EV-16', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'EV-17', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'EV-18', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'NW-01', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'NW-02', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'NW-03', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'NW-04', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'NW-05', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'NW-06', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'NW-07', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'NW-08', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'NW-09', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'NW-10', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'NW-11', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'NW-12', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'NW-13', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'NW-14', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PL-01', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PL-02', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PL-03', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PL-04', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PL-05', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PL-06', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PL-07', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PL-08', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PL-09', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PL-10', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PL-11', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PL-12', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PL-13', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PH-01', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PH-02', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PH-03', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PH-04', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PH-05', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PH-06', 'both', '[true, false]'::jsonb, 0, 'false', true),
  ('data-audit', 'PH-07', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PH-08', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PH-09', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'PH-10', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'GM-01', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'GM-02', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'GM-03', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'GM-04', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'GM-05', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'GM-06', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'GM-07', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'GM-08', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'GM-09', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'SEC-01', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'SEC-02', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'SEC-03', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'SEC-04', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'SEC-05', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'OPS-01', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'OPS-02', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'OPS-03', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'OPS-04', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'APP-01', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'APP-02', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'APP-03', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'APP-04', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'APP-05', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'APP-06', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'APP-07', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('data-audit', 'APP-08', 'both', '[true, true]'::jsonb, 0, 'true', false);
