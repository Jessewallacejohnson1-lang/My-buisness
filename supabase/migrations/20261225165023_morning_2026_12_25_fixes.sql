-- Morning report 2026-12-25: two fixes, Jesse's yes to both in the day chat.

-- Fixed by hand (start_time, location, lat, lng): The tournament's own page and its Dec 23 schedule list it at 5:30 PM at Apollo High School; the league and Bound still say 8 PM at St. Cloud State.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The tournament''s own page and its Dec 23 schedule list it at 5:30 PM at Apollo High School; the league and Bound still say 8 PM at St. Cloud State.', jsonb_build_object('start_time', start_time, 'location', location, 'lat', lat, 'lng', lng)
  from public.club_events where id = '7b57b2c3-f090-4388-91d7-c19bcc2946a9';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set start_time = '5:30 PM', location = 'St. Cloud Apollo High School', lat = '45.57013', lng = '-94.21069' where id = '7b57b2c3-f090-4388-91d7-c19bcc2946a9';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (location): The sisters' own retreat, held with the monastic community.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The sisters'' own retreat, held with the monastic community.', jsonb_build_object('location', location)
  from public.club_events where id = 'bbaf11eb-7eb3-45f7-994d-2070e99afb91';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set location = 'Saint Benedict''s Monastery' where id = 'bbaf11eb-7eb3-45f7-994d-2070e99afb91';
  alter table public.club_events enable trigger club_events_moved;
end $$;
