-- Later Events whose day, hour, place or age was wrong, and two shown twice, each read again on its host's page on 2027-01-01
-- (BP app watch-every-place 95; Jesse, 2027-01-01: "yes to both and push").
-- Fixed by hand (event_date, shows_from): the organizer's page: Regional Meet at Atwood Memorial Center at SCSU, Tuesday, March 2, 2027; March 10 was 2026's
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the organizer''s page: Regional Meet at Atwood Memorial Center at SCSU, Tuesday, March 2, 2027; March 10 was 2026''s', jsonb_build_object('event_date', event_date, 'shows_from', shows_from)
  from public.club_events where id = '831b9575-9b74-4192-826d-ef6c9032d4ad';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set event_date = '2027-03-02', shows_from = '2027-02-16' where id = '831b9575-9b74-4192-826d-ef6c9032d4ad';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (start_time): the host's schedule: registration ends 8 AM, round one is 9 AM
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the host''s schedule: registration ends 8 AM, round one is 9 AM', jsonb_build_object('start_time', start_time)
  from public.club_events where id = '8bf10103-c791-45b5-adb4-e26dd6dcd8b8';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set start_time = '9 AM' where id = '8bf10103-c791-45b5-adb4-e26dd6dcd8b8';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Taken out (other), kept 8bf10103: the host runs one speech tournament that day, Speech Madness
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 8bf10103. By hand, other: the host runs one speech tournament that day, Speech Madness', jsonb_build_object('status', status)
from public.club_events where id = 'e56109c1-3b97-4411-9321-a3e2a25a9735';
update public.club_events set status = 'rejected', review_reason = 'other' where id = 'e56109c1-3b97-4411-9321-a3e2a25a9735';
-- Fixed by hand (start_time, location): the championship's agenda for Mar 4: pits open for teams at 3, the opening ceremony is 5:30 PM
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the championship''s agenda for Mar 4: pits open for teams at 3, the opening ceremony is 5:30 PM', jsonb_build_object('start_time', start_time, 'location', location)
  from public.club_events where id = 'f218ea95-c202-404f-810a-a4777ff212f9';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set start_time = '5:30 PM', location = 'River''s Edge Convention Center, St. Cloud' where id = 'f218ea95-c202-404f-810a-a4777ff212f9';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (start_time, location): the championship's agenda for Mar 5: doors open at 8, the opening ceremony is 8:30 AM
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the championship''s agenda for Mar 5: doors open at 8, the opening ceremony is 8:30 AM', jsonb_build_object('start_time', start_time, 'location', location)
  from public.club_events where id = '0a998ea4-d045-4af4-844d-733ca3e3cac0';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set start_time = '8:30 AM', location = 'River''s Edge Convention Center, St. Cloud' where id = '0a998ea4-d045-4af4-844d-733ca3e3cac0';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (start_time): the host's schedule: registration 8:30, round one 10 AM
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the host''s schedule: registration 8:30, round one 10 AM', jsonb_build_object('start_time', start_time)
  from public.club_events where id = 'f57d28b5-3ef6-489a-85f8-e375bb0d7aa7';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set start_time = '10 AM' where id = 'f57d28b5-3ef6-489a-85f8-e375bb0d7aa7';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (start_time): the host's agenda: teams check in from 7:30, the first matches are 9:15 AM
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the host''s agenda: teams check in from 7:30, the first matches are 9:15 AM', jsonb_build_object('start_time', start_time)
  from public.club_events where id = '30feb803-9d94-484a-a297-83dd37c041b8';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set start_time = '9:15 AM' where id = '30feb803-9d94-484a-a297-83dd37c041b8';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (location): the varsity page says Court 4
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the varsity page says Court 4', jsonb_build_object('location', location)
  from public.club_events where id = 'd37ea40d-c488-49fa-81a3-9e995d84f3df';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set location = 'Monticello High School Fieldhouse Court 4' where id = 'd37ea40d-c488-49fa-81a3-9e995d84f3df';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (location): the host's page says the middle school's Activity Center, not the high school
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the host''s page says the middle school''s Activity Center, not the high school', jsonb_build_object('location', location)
  from public.club_events where id = '7a09edda-c86c-41ff-91d6-7a82ba9c6fd0';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set location = 'HLWW Middle School Activity Center, Howard Lake' where id = '7a09edda-c86c-41ff-91d6-7a82ba9c6fd0';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (ages): the baker's posts: it is her Mini & Me class, for someone coming with a child
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the baker''s posts: it is her Mini & Me class, for someone coming with a child', jsonb_build_object('ages', ages)
  from public.club_events where id = '2e670955-e98b-41ca-9cfb-0b60f81b4be9';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set ages = 'Families' where id = '2e670955-e98b-41ca-9cfb-0b60f81b4be9';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Taken out (other), kept 11dd1a42: the city's one puzzle competition on two cards; the copy kept has the place, the price a team pays and the prizes
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 11dd1a42. By hand, other: the city''s one puzzle competition on two cards; the copy kept has the place, the price a team pays and the prizes', jsonb_build_object('status', status)
from public.club_events where id = 'd48b2608-3637-4b7c-a539-df13bdf7cacb';
update public.club_events set status = 'rejected', review_reason = 'other' where id = 'd48b2608-3637-4b7c-a539-df13bdf7cacb';
-- Fixed by hand (signup_by, ages): the city's catalog: Adult Puzzle Competition, registration Nov 25 to Jan 18
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the city''s catalog: Adult Puzzle Competition, registration Nov 25 to Jan 18', jsonb_build_object('signup_by', signup_by, 'ages', ages)
  from public.club_events where id = '11dd1a42-1841-4d9a-b85a-1853620db4a0';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set signup_by = '2027-01-18', ages = 'Adults' where id = '11dd1a42-1841-4d9a-b85a-1853620db4a0';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (all_day, start_time, end_at): the shop's page: Saturday, January 23rd from 10:00am-12:30pm
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the shop''s page: Saturday, January 23rd from 10:00am-12:30pm', jsonb_build_object('all_day', all_day, 'start_time', start_time, 'end_at', end_at)
  from public.club_events where id = '7cbea9db-bba6-4d6d-bd90-df3e242d1de9';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set all_day = 'false', start_time = '10 AM', end_at = '2027-01-23T12:30:00-06:00' where id = '7cbea9db-bba6-4d6d-bd90-df3e242d1de9';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (all_day, start_time): the shop's page: Thursday, February 4th at 6:30 pm
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the shop''s page: Thursday, February 4th at 6:30 pm', jsonb_build_object('all_day', all_day, 'start_time', start_time)
  from public.club_events where id = '47a618d0-6e7f-48df-aebb-e3e4ceb1f72e';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set all_day = 'false', start_time = '6:30 PM' where id = '47a618d0-6e7f-48df-aebb-e3e4ceb1f72e';
  alter table public.club_events enable trigger club_events_moved;
end $$;
