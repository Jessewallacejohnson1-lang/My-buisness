-- Kennedy Theater's show read "Kennedy Theater presents": the writer cut its name off (BP app watch-every-place 70).
-- Fixed by hand (title): Apollo's own calendar names the show: Kennedy Theater presents: High School Musical Jr.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Apollo''s own calendar names the show: Kennedy Theater presents: High School Musical Jr.', jsonb_build_object('title', title)
  from public.club_events where id = '7bf5d0d1-7506-4cf9-b6c1-3e02840e7bcd';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set title = 'High School Musical Jr.' where id = '7bf5d0d1-7506-4cf9-b6c1-3e02840e7bcd';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (title): Apollo's own calendar names the show: Kennedy Theater presents: High School Musical Jr.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Apollo''s own calendar names the show: Kennedy Theater presents: High School Musical Jr.', jsonb_build_object('title', title)
  from public.club_events where id = '40ad8fbf-4873-49af-8b46-d971a7a024a1';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set title = 'High School Musical Jr.' where id = '40ad8fbf-4873-49af-8b46-d971a7a024a1';
  alter table public.club_events enable trigger club_events_moved;
end $$;
