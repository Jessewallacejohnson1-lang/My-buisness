-- Two Group Birth Classes with last spring's dates taken out (BP app watch-every-place 73; Jesse's standing yes, 2026-10-29 and 2026-11-03).
-- Taken out (wrong_when): Last spring's date: the clinic's page says every 3rd Monday and May 18, a Monday in 2026 and a Tuesday in 2027
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, wrong_when: Last spring''s date: the clinic''s page says every 3rd Monday and May 18, a Monday in 2026 and a Tuesday in 2027', jsonb_build_object('status', status)
from public.club_events where id = '3532de61-e088-4df4-b590-9e0959ee3375';
update public.club_events set status = 'rejected', review_reason = 'wrong_when' where id = '3532de61-e088-4df4-b590-9e0959ee3375';
-- Taken out (wrong_when): Last spring's date: the clinic's page lists June 22 beside Monday classes, a Monday in 2026 and a Tuesday in 2027
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, wrong_when: Last spring''s date: the clinic''s page lists June 22 beside Monday classes, a Monday in 2026 and a Tuesday in 2027', jsonb_build_object('status', status)
from public.club_events where id = 'eb1b0dc5-31d6-4a37-888d-ff89f9b5f939';
update public.club_events set status = 'rejected', review_reason = 'wrong_when' where id = 'eb1b0dc5-31d6-4a37-888d-ff89f9b5f939';
