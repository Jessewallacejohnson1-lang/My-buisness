-- Church of Saint Joseph, two Thursday Events moved to Tuesday by mistake (BP app backlog 57; Jesse's yes, 2026-12-14).
-- The writer linked each Thursday item to the Tuesday series' Church Center page; the feed judge read that page and
-- "fixed" the day to Tuesday, so Feb 9 showed each twice. Nobody was Going to any of them.

-- Adoration: Church Center event 189227088 says "Every Thursday", Thursday, February 11, 2027, 9–9:30am.
-- Was event_date 2027-02-09, end_at 2027-02-09 15:30 UTC, source_url .../189226973 (the Tuesday one).
-- A correction is no move: the moved trigger is off.
do $$
begin
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events
     set event_date = '2027-02-11', end_at = '2027-02-11 15:30:00+00',
         source_url = 'https://church-of-st-joseph-470993.churchcenter.com/calendar/event/189227088'
   where id = '35d669dd-e55f-402f-894d-8f6f830fd7aa' and event_date = '2027-02-09';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Contemporary Choir Practice: the church lists it "Every Tuesday" only (234311877, -78, -79, -80: Feb 2, 9, 16, 23,
-- 7–8:30pm); its list for Thursday Feb 11 has Adult Choir Practice 6:30–8:30pm, no Contemporary one. The Feb 11 item became a double of Feb 9 (kept c684fb12,
-- with source_uid page:2027-02-09T1900). Take the double out. Was status 'approved', review_reason null.
update public.club_events set status = 'rejected', review_reason = 'other'
 where id = '2e644243-1b13-4522-ab5f-783e98e46ea1' and status = 'approved';
