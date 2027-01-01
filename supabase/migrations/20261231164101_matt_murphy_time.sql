-- Fixed by hand (start_time, end_at): the post says live music 7 to 9 PM; 4 PM is when Bad Habit opens
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the post says live music 7 to 9 PM; 4 PM is when Bad Habit opens', jsonb_build_object('start_time', start_time, 'end_at', end_at)
  from public.club_events where id = 'f7f67341-a6a0-407d-8059-cf59fbe1f541';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set start_time = '7 PM', end_at = '2027-01-01 03:00:00+00' where id = 'f7f67341-a6a0-407d-8059-cf59fbe1f541';
  alter table public.club_events enable trigger club_events_moved;
end $$;
