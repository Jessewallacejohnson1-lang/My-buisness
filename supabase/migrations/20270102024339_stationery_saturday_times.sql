-- Two Stationery Saturdays had no time; the shop's own calendar (mcbrunopress.com/events-1) gives one
-- (BP app watch-every-place 97; Jesse, 2027-01-01: "yes to both").
-- Fixed by hand (start_time, end_at, all_day): the shop's calendar: Saturday, January 16, 10:00 AM to 12:00 PM
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the shop''s calendar: Saturday, January 16, 10:00 AM to 12:00 PM', jsonb_build_object('start_time', start_time, 'end_at', end_at, 'all_day', all_day)
  from public.club_events where id = '23caa455-779e-4454-bdc1-8b061b729d62';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set start_time = '10 AM', end_at = '2027-01-16T12:00:00-06:00', all_day = 'false' where id = '23caa455-779e-4454-bdc1-8b061b729d62';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (start_time, end_at, all_day): the shop's calendar: Saturday, February 20, 10:00 AM to 11:00 AM
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the shop''s calendar: Saturday, February 20, 10:00 AM to 11:00 AM', jsonb_build_object('start_time', start_time, 'end_at', end_at, 'all_day', all_day)
  from public.club_events where id = '25d5f60f-54f3-4323-802b-c424e4e6a34b';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set start_time = '10 AM', end_at = '2027-02-20T11:00:00-06:00', all_day = 'false' where id = '25d5f60f-54f3-4323-802b-c424e4e6a34b';
  alter table public.club_events enable trigger club_events_moved;
end $$;
