-- Kennedy's PTO meeting of Jan 12 showed the school's address; its title says The House (BP app watch-every-place 70; Jesse's yes, 2026-12-25).
-- Fixed by hand (location, place_entry_id, lat, lng): Its title names The House; Kennedy's calendar, read from this Mac on 2026-12-25, gives The House in Saint Joseph.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Its title names The House; Kennedy''s calendar, read from this Mac on 2026-12-25, gives The House in Saint Joseph.', jsonb_build_object('location', location, 'place_entry_id', place_entry_id, 'lat', lat, 'lng', lng)
  from public.club_events where id = '19868c18-cb25-4f73-a007-8bd029aa28ac';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set location = 'The House', place_entry_id = 'food-house-tap', lat = '45.56413', lng = '-94.32193' where id = '19868c18-cb25-4f73-a007-8bd029aa28ac';
  alter table public.club_events enable trigger club_events_moved;
end $$;
