-- High School Musical Jr., Jan 8 and 9, is Kennedy's show in Apollo's auditorium: its host, end, price, age and a short About
-- (BP app right-host and short-abouts; Jesse, 2027-01-01: "yes to all 3"). Kennedy's calendar lists it 7 to 8 PM and 3 to 4 PM;
-- the price is District 742's Facebook post of Dec 31, 2026. The listing id and link stay Apollo's: its calendar is the one
-- the morning read finds the row by, and that read keeps each fact fixed here while Apollo's listing still says the old one.
-- Fixed by hand (source_name, end_at, price, ages, description, about_written_at): Kennedy Theater presents it; Apollo lends the auditorium
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Kennedy Theater presents it; Apollo lends the auditorium', jsonb_build_object('source_name', source_name, 'end_at', end_at, 'price', price, 'ages', ages, 'description', description, 'about_written_at', about_written_at)
  from public.club_events where id = '7bf5d0d1-7506-4cf9-b6c1-3e02840e7bcd';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_name = 'Kennedy Community School', end_at = '2027-01-08T20:00:00-06:00', price = '$5 adults, $3 students', ages = null, description = 'Kennedy Community School puts on this musical at Apollo High School.', about_written_at = '2027-01-02T01:05:35+00:00' where id = '7bf5d0d1-7506-4cf9-b6c1-3e02840e7bcd';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (source_name, end_at, price, ages, description, about_written_at): Kennedy Theater presents it; Apollo lends the auditorium
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Kennedy Theater presents it; Apollo lends the auditorium', jsonb_build_object('source_name', source_name, 'end_at', end_at, 'price', price, 'ages', ages, 'description', description, 'about_written_at', about_written_at)
  from public.club_events where id = '40ad8fbf-4873-49af-8b46-d971a7a024a1';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_name = 'Kennedy Community School', end_at = '2027-01-09T16:00:00-06:00', price = '$5 adults, $3 students', ages = null, description = 'Kennedy Community School puts on this musical at Apollo High School.', about_written_at = '2027-01-02T01:05:35+00:00' where id = '40ad8fbf-4873-49af-8b46-d971a7a024a1';
  alter table public.club_events enable trigger club_events_moved;
end $$;
