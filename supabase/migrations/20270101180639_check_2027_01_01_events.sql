-- This morning's 40 new Events, read by two checkers each after they were live (BP app watch-every-place 92; Jesse, 2027-01-01: "yes").
-- Taken out (wrong_when): The House's post of Dec 28 says Tuesday, which was Dec 29; its winter trivia was Dec 15, 22 and 29. Nothing of the host's names Jan 5
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, wrong_when: The House''s post of Dec 28 says Tuesday, which was Dec 29; its winter trivia was Dec 15, 22 and 29. Nothing of the host''s names Jan 5', jsonb_build_object('status', status)
from public.club_events where id = 'c2c230bf-228b-46c6-a5f0-d12828dcb594';
update public.club_events set status = 'rejected', review_reason = 'wrong_when' where id = 'c2c230bf-228b-46c6-a5f0-d12828dcb594';
-- Taken out (other), kept 0eb65134: the same class from the school's course list, with no time and the wrong place; the one kept has 9 AM at Milk & Honey Ciders
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 0eb65134. By hand, other: the same class from the school''s course list, with no time and the wrong place; the one kept has 9 AM at Milk & Honey Ciders', jsonb_build_object('status', status)
from public.club_events where id = '1f195e54-cef0-4174-a56d-b4f5787d3d35';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '1f195e54-cef0-4174-a56d-b4f5787d3d35';
-- Taken out (other), kept 8505377b: the same class from the school's course list, with no time and the wrong place; the one kept has 1 PM at Milk & Honey Ciders
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 8505377b. By hand, other: the same class from the school''s course list, with no time and the wrong place; the one kept has 1 PM at Milk & Honey Ciders', jsonb_build_object('status', status)
from public.club_events where id = '39d9543e-7767-4c22-85f5-016bb3fac11b';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '39d9543e-7767-4c22-85f5-016bb3fac11b';
-- Taken out (other), kept f0a223e1: the same retreat from the same page of the parish's calendar
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as f0a223e1. By hand, other: the same retreat from the same page of the parish''s calendar', jsonb_build_object('status', status)
from public.club_events where id = '1412dc04-41e2-4d76-8725-15a9a195cbe2';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '1412dc04-41e2-4d76-8725-15a9a195cbe2';
-- Taken out (other): an employers' table for the colleges' own students ("Hey Students! ... stop by between classes"); career Events only students go to stay out (Jesse, 2026-10-14)
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, other: an employers'' table for the colleges'' own students ("Hey Students! ... stop by between classes"); career Events only students go to stay out (Jesse, 2026-10-14)', jsonb_build_object('status', status)
from public.club_events where id = 'b9c5b249-548e-4158-830b-6db2dc6b2fbc';
update public.club_events set status = 'rejected', review_reason = 'other' where id = 'b9c5b249-548e-4158-830b-6db2dc6b2fbc';
-- Taken out (other): an employers' table for the colleges' own students ("Hey Students! ... stop by between classes"); career Events only students go to stay out (Jesse, 2026-10-14)
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, other: an employers'' table for the colleges'' own students ("Hey Students! ... stop by between classes"); career Events only students go to stay out (Jesse, 2026-10-14)', jsonb_build_object('status', status)
from public.club_events where id = 'dad2bad6-9b4f-4be7-91a9-21b31791f1cd';
update public.club_events set status = 'rejected', review_reason = 'other' where id = 'dad2bad6-9b4f-4be7-91a9-21b31791f1cd';
