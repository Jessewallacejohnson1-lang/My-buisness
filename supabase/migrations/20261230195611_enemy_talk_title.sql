-- The Jan 29 Theology Day talk takes the School of Theology's own name for it (Jesse's yes, 2026-12-30).
-- Fixed by hand (title): The School's own name for the talk; the app had shortened the calendar's long title.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The School''s own name for the talk; the app had shortened the calendar''s long title.', jsonb_build_object('title', title)
  from public.club_events where id = '35d10868-a645-4b54-8c91-1fd0a87fd7e7';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set title = 'And Who Is My Enemy?' where id = '35d10868-a645-4b54-8c91-1fd0a87fd7e7';
  alter table public.club_events enable trigger club_events_moved;
end $$;
