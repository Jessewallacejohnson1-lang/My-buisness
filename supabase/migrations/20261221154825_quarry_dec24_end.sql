-- Free Holiday Movies at Quarry Cinema (5627b2a7): two shows, Dec 24 and Dec 25 at 10 AM (quarrycinema.com, "December
-- 24th & 25th", "Showtime: 10am"; its Schedule since 20261219200211). Its end was the all-day end left from Dec 7
-- (midnight after Dec 25). It now ends an hour after Christmas Day's show, as the Dec 12 and Dec 19 weekends do
-- (Jesse, 2026-12-21, BP app backlog 86). Stamped by hand so a re-read keeps it; an end is no move.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed',
         'By hand: two shows, Dec 24 and 25 at 10 AM; it ends an hour after the last, as the other weekends do.',
         jsonb_build_object('end_at', end_at)
  from public.club_events
  where id = '5627b2a7-af25-4f83-a09a-6f4a2d122787' and end_at = '2026-12-26 06:00+00';

  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set end_at = '2026-12-25 17:00+00'
   where id = '5627b2a7-af25-4f83-a09a-6f4a2d122787' and end_at = '2026-12-26 06:00+00';
  alter table public.club_events enable trigger club_events_moved;
end $$;
