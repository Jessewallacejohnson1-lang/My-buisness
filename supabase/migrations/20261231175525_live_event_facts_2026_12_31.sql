-- Facts on live Events, each read on its host's own page (watch-every-place 92; Jesse's yes, 2026-12-31: "yes to all continue").
-- Fixed by hand (ages): the 7 PM show is 'Fun for the whole family'; 16+ is the 10 PM show's, and the About says so
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the 7 PM show is ''Fun for the whole family''; 16+ is the 10 PM show''s, and the About says so', jsonb_build_object('ages', ages)
  from public.club_events where id = '2a8e8d21-ff4c-4323-a971-a81f5dcd3285';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set ages = null where id = '2a8e8d21-ff4c-4323-a971-a81f5dcd3285';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (source_url): Krewe's own page about the night, not its general booking page
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Krewe''s own page about the night, not its general booking page', jsonb_build_object('source_url', source_url)
  from public.club_events where id = '3df20724-5b01-463b-a841-16fb615ad302';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_url = 'https://krewemn.com/saint-joseph-krewe-restaurant-events' where id = '3df20724-5b01-463b-a841-16fb615ad302';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (description): the County's flyer: update by noon January 8th, the day itself
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the County''s flyer: update by noon January 8th, the day itself', jsonb_build_object('description', description)
  from public.club_events where id = '93caae35-555b-4e3a-8d04-c49ce53e3440';
  update public.club_events set description = 'Walk 4.2 miles of lit trails by flashlight or headlamp, warm up at the bonfires with s''mores, and enjoy cookies and hot drinks while supplies last. Raffle prizes too. It is a hiking event if snow is not enough for skiing; the park posts an alter table public.club_events disable trigger club_events_moved;
  update by noon on Jan 8 about ski trails and equipment.' where id = '93caae35-555b-4e3a-8d04-c49ce53e3440';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (price, end_at): the council's own page
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the council''s own page', jsonb_build_object('price', price, 'end_at', end_at)
  from public.club_events where id = '5f0eb73e-3cef-4d2b-91c8-17d1bb1b1e43';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set price = '$45 plus $1.13 ticket fee', end_at = '2027-01-06T17:00:00-06:00' where id = '5f0eb73e-3cef-4d2b-91c8-17d1bb1b1e43';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (end_at): the Post's own calendar, 1:30 to 4 PM
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the Post''s own calendar, 1:30 to 4 PM', jsonb_build_object('end_at', end_at)
  from public.club_events where id = '666f03e6-75a5-4e10-9632-4ce53b0a3b80';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set end_at = '2027-01-06T16:00:00-06:00' where id = '666f03e6-75a5-4e10-9632-4ce53b0a3b80';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (end_at): the Post's own calendar, 1:30 to 4 PM
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: the Post''s own calendar, 1:30 to 4 PM', jsonb_build_object('end_at', end_at)
  from public.club_events where id = '9cef6677-cf5c-4580-917d-b2bf40c44a71';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set end_at = '2027-01-13T16:00:00-06:00' where id = '9cef6677-cf5c-4580-917d-b2bf40c44a71';
  alter table public.club_events enable trigger club_events_moved;
end $$;

