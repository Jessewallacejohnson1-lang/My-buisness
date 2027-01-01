-- Eight real Events with a wrong fact and one its host hasn't placed, from the Jan 1 check (BP app watch-every-place 92; Jesse, 2027-01-01: "yes").
-- Fixed by hand (all_day, start_time, end_at, location, place_entry_id, ages, description, about_written_at): the course's own page: 9:30am-4:30pm, at Milk and Honey Ciders, 18+, or 12+ with an adult
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the course''s own page: 9:30am-4:30pm, at Milk and Honey Ciders, 18+, or 12+ with an adult', jsonb_build_object('all_day', all_day, 'start_time', start_time, 'end_at', end_at, 'location', location, 'place_entry_id', place_entry_id, 'ages', ages, 'description', description, 'about_written_at', about_written_at)
  from public.club_events where id = 'c418ca46-5ef7-4f5b-a626-9e2a0ff05394';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set all_day = 'false', start_time = '9:30 AM', end_at = '2027-03-06T16:30:00-06:00', location = 'Milk & Honey Ciders', place_entry_id = 'milk-and-honey-ciders', ages = '18+', description = 'Avon Hills Folk School''s class on psyanky eggs, held at Milk & Honey Ciders. For ages 18 and up, or 12 and up with an adult. You register through the school''s courses page.', about_written_at = '2027-01-01T20:04:17Z' where id = 'c418ca46-5ef7-4f5b-a626-9e2a0ff05394';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (all_day, start_time, end_at, ages): the course's own page: 9am-3:30pm, 18+
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the course''s own page: 9am-3:30pm, 18+', jsonb_build_object('all_day', all_day, 'start_time', start_time, 'end_at', end_at, 'ages', ages)
  from public.club_events where id = '74b143c5-6011-426c-8d9a-1fa28504eb7b';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set all_day = 'false', start_time = '9 AM', end_at = '2027-04-17T15:30:00-05:00', ages = '18+' where id = '74b143c5-6011-426c-8d9a-1fa28504eb7b';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (all_day, start_time, end_at, ages, description, about_written_at): the course's own page: 9am-12pm, 18+, or 14+ with accompanying adult
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the course''s own page: 9am-12pm, 18+, or 14+ with accompanying adult', jsonb_build_object('all_day', all_day, 'start_time', start_time, 'end_at', end_at, 'ages', ages, 'description', description, 'about_written_at', about_written_at)
  from public.club_events where id = '055868a2-ef25-4dfc-a182-53ab346652ca';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set all_day = 'false', start_time = '9 AM', end_at = '2027-04-24T12:00:00-05:00', ages = '18+', description = 'A hands-on course at the Avon Hills Folk School where you make your own charcuterie board. For ages 18 and up, or 14 and up with an adult. Sign up through the school''s course list.', about_written_at = '2027-01-01T20:04:17Z' where id = '055868a2-ef25-4dfc-a182-53ab346652ca';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (all_day, start_time, end_at, ages): the course's own page: 1pm-4pm, 14+
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the course''s own page: 1pm-4pm, 14+', jsonb_build_object('all_day', all_day, 'start_time', start_time, 'end_at', end_at, 'ages', ages)
  from public.club_events where id = '48ab92c2-5727-4c5a-8f31-2dea59f439b5';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set all_day = 'false', start_time = '1 PM', end_at = '2027-05-01T16:00:00-05:00', ages = '14+' where id = '48ab92c2-5727-4c5a-8f31-2dea59f439b5';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (title): the parish's calendar: First Reconciliation and Practice for First Communion; the title is Jesse's yes, 2027-01-01
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the parish''s calendar: First Reconciliation and Practice for First Communion; the title is Jesse''s yes, 2027-01-01', jsonb_build_object('title', title)
  from public.club_events where id = '1a54aed3-648a-4c6c-9892-33b7c0663633';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set title = 'First Reconciliation and First Communion Practice' where id = '1a54aed3-648a-4c6c-9892-33b7c0663633';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (location): Clemens Library is at CSB in St. Joseph, only Alcuin is in Collegeville
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Clemens Library is at CSB in St. Joseph, only Alcuin is in Collegeville', jsonb_build_object('location', location)
  from public.club_events where id = '74f3d0e9-42d5-4765-ac91-df285cf13e51';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set location = 'Clemens and Alcuin Libraries' where id = '74f3d0e9-42d5-4765-ac91-df285cf13e51';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (location): Clemens Library is at CSB in St. Joseph, only Alcuin is in Collegeville
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Clemens Library is at CSB in St. Joseph, only Alcuin is in Collegeville', jsonb_build_object('location', location)
  from public.club_events where id = '0a76b756-30dd-462f-bfc7-63ce16a58223';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set location = 'Clemens and Alcuin Libraries' where id = '0a76b756-30dd-462f-bfc7-63ce16a58223';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (source_url): the Lions' parade page, not their meeting calendar
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the Lions'' parade page, not their meeting calendar', jsonb_build_object('source_url', source_url)
  from public.club_events where id = '09cd2b53-87aa-4ebc-b95e-86f5b3dbe793';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_url = 'https://e-clubhouse.org/sites/stjosephmn/page-7.php' where id = '09cd2b53-87aa-4ebc-b95e-86f5b3dbe793';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Taken out (wrong_place): the parish's calendar doesn't say where it is; it comes back for a new check when the page does
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, wrong_place: the parish''s calendar doesn''t say where it is; it comes back for a new check when the page does', jsonb_build_object('status', status)
from public.club_events where id = '592ae06f-4fb7-4229-b2f6-a5114ac5c00c';
update public.club_events set status = 'rejected', review_reason = 'wrong_place' where id = '592ae06f-4fb7-4229-b2f6-a5114ac5c00c';
