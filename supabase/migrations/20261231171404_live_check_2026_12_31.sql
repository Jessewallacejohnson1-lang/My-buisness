-- The Events live for Dec 31 to Jan 14, each checked by two agents on its host's own page before Launch (watch-every-place 92).
-- Taken out (other): gone from the church's own calendar, its page is a 404
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, other: gone from the church''s own calendar, its page is a 404', jsonb_build_object('status', status)
from public.club_events where id = '2e273d3b-bd12-4f26-8133-7e059d2c4dd0';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '2e273d3b-bd12-4f26-8133-7e059d2c4dd0';

-- Taken out (other): gone from the church's own calendar, its page is a 404; a funeral is that morning
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, other: gone from the church''s own calendar, its page is a 404; a funeral is that morning', jsonb_build_object('status', status)
from public.club_events where id = '556f6259-7591-4be2-a7a2-d6d073bd90b5';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '556f6259-7591-4be2-a7a2-d6d073bd90b5';

-- Taken out (other): gone from the church's own calendar, its page is a 404; a funeral is that morning
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, other: gone from the church''s own calendar, its page is a 404; a funeral is that morning', jsonb_build_object('status', status)
from public.club_events where id = 'afb3fa93-437a-49e2-acd5-160e808a131e';
update public.club_events set status = 'rejected', review_reason = 'other' where id = 'afb3fa93-437a-49e2-acd5-160e808a131e';

-- Taken out (wrong_title): the maker's own page has a Hand Knit Chunky Pillow Experience at Bad Habit that night, no paint night
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, wrong_title: the maker''s own page has a Hand Knit Chunky Pillow Experience at Bad Habit that night, no paint night', jsonb_build_object('status', status)
from public.club_events where id = '3673040e-f519-42e2-b4dc-608b38f9507d';
update public.club_events set status = 'rejected', review_reason = 'wrong_title' where id = '3673040e-f519-42e2-b4dc-608b38f9507d';

-- Taken out (other): the boutique's own page has no night on Jan 14
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, other: the boutique''s own page has no night on Jan 14', jsonb_build_object('status', status)
from public.club_events where id = '2596eb49-b816-400d-80c6-3e7a96113101';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '2596eb49-b816-400d-80c6-3e7a96113101';

-- Taken out (other): not on the House of Prayer's own calendar, whose January is full of its other sits
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, other: not on the House of Prayer''s own calendar, whose January is full of its other sits', jsonb_build_object('status', status)
from public.club_events where id = '874fedfe-76b0-4f57-9ceb-3247ff56c111';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '874fedfe-76b0-4f57-9ceb-3247ff56c111';

-- Taken out (other): the Abbey guesthouse's page says it is full, and our About told people to reserve
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, other: the Abbey guesthouse''s page says it is full, and our About told people to reserve', jsonb_build_object('status', status)
from public.club_events where id = '5a409fdb-f556-4e72-9a6a-b009b912f045';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '5a409fdb-f556-4e72-9a6a-b009b912f045';

-- Taken out (not_event): for Kennedy's own students during the school day, not neighbors
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, not_event: for Kennedy''s own students during the school day, not neighbors', jsonb_build_object('status', status)
from public.club_events where id = '04556088-c4fd-4e54-b51e-bab8f02f5e60';
update public.club_events set status = 'rejected', review_reason = 'not_event' where id = '04556088-c4fd-4e54-b51e-bab8f02f5e60';

