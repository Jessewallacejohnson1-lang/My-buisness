-- Facts of games to come, put right by hand (BP app watch-every-place 76): every game was held against its own source on
-- 2026-12-31, and Jesse said yes to the corrections that day. 4 home teams, 3 titles, 33 map pins (one with its place line) and one
-- team's color: 40 Events and 1 team. Each change leaves a feed_judgments row whose `was` holds what it replaced (backlog 55), so the
-- next morning's read keeps it. Each holds only while the row still says what the check found (the `and` lines): a row
-- the morning changed since is left alone.
-- Left out, no fault after all: the gym of 028444df (Bound's game page says the Lower Gym, backlog 55) and the links of
-- aac2fae7 and ac2aaeea (Bound's own calendar gives that link, one page for both days of the meet).

-- The home team first, its school as host, with the values the fixed reader writes (read_events.NEARBY).

-- 2027-01-07 River Lakes Boys Hockey vs Sauk Rapids
-- Fixed by hand (title, team_ids, source_name, source_url, description, place_entry_id): The home team goes first and its school hosts: Bound lists it at home, on its own rink.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The home team goes first and its school hosts: Bound lists it at home, on its own rink.', jsonb_build_object('title', title, 'team_ids', team_ids, 'source_name', source_name, 'source_url', source_url, 'description', description, 'place_entry_id', place_entry_id)
  from public.club_events where id = '17ae2073-ea8a-473a-829e-bbbbeb26db3c'
    and title = 'River Lakes Boys Hockey vs Sauk Rapids' and team_ids = '{river-lakes,sauk-rapids-rice}' and source_name = 'Albany High School' and source_url = 'https://www.mshsl.org/group/8/full-schedule' and description = 'Varsity boys hockey: River Lakes and Sauk Rapids-Rice play.' and place_entry_id = 'albany-high-school';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set title = 'Sauk Rapids Boys Hockey vs River Lakes', team_ids = '{sauk-rapids-rice,river-lakes}', source_name = 'Sauk Rapids-Rice High School', source_url = 'https://www.mshsl.org/group/506/full-schedule', description = 'Varsity boys hockey: Sauk Rapids-Rice hosts River Lakes.', place_entry_id = 'sauk-rapids-rice-high-school' where id = '17ae2073-ea8a-473a-829e-bbbbeb26db3c'
    and title = 'River Lakes Boys Hockey vs Sauk Rapids' and team_ids = '{river-lakes,sauk-rapids-rice}' and source_name = 'Albany High School' and source_url = 'https://www.mshsl.org/group/8/full-schedule' and description = 'Varsity boys hockey: River Lakes and Sauk Rapids-Rice play.' and place_entry_id = 'albany-high-school';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-12 St. Cloud Boys Hockey vs Sartell
-- Fixed by hand (title, team_ids, source_name, source_url, description): The home team goes first and its school hosts: Bound lists it at home, on its own rink.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The home team goes first and its school hosts: Bound lists it at home, on its own rink.', jsonb_build_object('title', title, 'team_ids', team_ids, 'source_name', source_name, 'source_url', source_url, 'description', description)
  from public.club_events where id = '351e21b0-b6da-4264-b598-ec43a74e1735'
    and title = 'St. Cloud Boys Hockey vs Sartell' and team_ids = '{st-cloud,sartell}' and source_name = 'Apollo High School' and source_url = 'https://www.mshsl.org/group/635/full-schedule' and description = 'Varsity boys hockey: St. Cloud and Sartell play.';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set title = 'Sartell Boys Hockey vs St. Cloud', team_ids = '{sartell,st-cloud}', source_name = 'Sartell High School', source_url = 'https://www.mshsl.org/group/504/full-schedule', description = 'Varsity boys hockey: Sartell hosts St. Cloud.' where id = '351e21b0-b6da-4264-b598-ec43a74e1735'
    and title = 'St. Cloud Boys Hockey vs Sartell' and team_ids = '{st-cloud,sartell}' and source_name = 'Apollo High School' and source_url = 'https://www.mshsl.org/group/635/full-schedule' and description = 'Varsity boys hockey: St. Cloud and Sartell play.';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-14 River Lakes Boys Hockey vs Sartell
-- Fixed by hand (title, team_ids, source_name, source_url, description): The home team goes first and its school hosts: Bound lists it at home, on its own rink.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The home team goes first and its school hosts: Bound lists it at home, on its own rink.', jsonb_build_object('title', title, 'team_ids', team_ids, 'source_name', source_name, 'source_url', source_url, 'description', description)
  from public.club_events where id = 'a79d66bf-acf7-40f4-9890-98cf25182456'
    and title = 'River Lakes Boys Hockey vs Sartell' and team_ids = '{river-lakes,sartell}' and source_name = 'Albany High School' and source_url = 'https://www.mshsl.org/group/8/full-schedule' and description = 'Varsity boys hockey: River Lakes and Sartell play.';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set title = 'Sartell Boys Hockey vs River Lakes', team_ids = '{sartell,river-lakes}', source_name = 'Sartell High School', source_url = 'https://www.mshsl.org/group/504/full-schedule', description = 'Varsity boys hockey: Sartell hosts River Lakes.' where id = 'a79d66bf-acf7-40f4-9890-98cf25182456'
    and title = 'River Lakes Boys Hockey vs Sartell' and team_ids = '{river-lakes,sartell}' and source_name = 'Albany High School' and source_url = 'https://www.mshsl.org/group/8/full-schedule' and description = 'Varsity boys hockey: River Lakes and Sartell play.';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-14 River Lakes Girls Hockey vs Sartell
-- Fixed by hand (title, team_ids, source_name, source_url, description, place_entry_id): The home team goes first and its school hosts: Bound lists it at home, on its own rink.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The home team goes first and its school hosts: Bound lists it at home, on its own rink.', jsonb_build_object('title', title, 'team_ids', team_ids, 'source_name', source_name, 'source_url', source_url, 'description', description, 'place_entry_id', place_entry_id)
  from public.club_events where id = 'e613cac3-b118-4441-bae2-41515e1356fa'
    and title = 'River Lakes Girls Hockey vs Sartell' and team_ids = '{river-lakes,sartell-sauk-rapids}' and source_name = 'Albany High School' and source_url = 'https://www.mshsl.org/group/8/full-schedule' and description = 'Varsity girls hockey: River Lakes and Sartell-Sauk Rapids play.' and place_entry_id = 'albany-high-school';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set title = 'Sartell Girls Hockey vs River Lakes', team_ids = '{sartell-sauk-rapids,river-lakes}', source_name = 'Sauk Rapids-Rice High School', source_url = 'https://www.mshsl.org/group/506/full-schedule', description = 'Varsity girls hockey: Sartell-Sauk Rapids hosts River Lakes.', place_entry_id = 'sauk-rapids-rice-high-school' where id = 'e613cac3-b118-4441-bae2-41515e1356fa'
    and title = 'River Lakes Girls Hockey vs Sartell' and team_ids = '{river-lakes,sartell-sauk-rapids}' and source_name = 'Albany High School' and source_url = 'https://www.mshsl.org/group/8/full-schedule' and description = 'Varsity girls hockey: River Lakes and Sartell-Sauk Rapids play.' and place_entry_id = 'albany-high-school';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- The Lumberjacks' three games that named only the visitors.

-- 2027-01-02 Hockey vs Alexandria Blizzard
-- Fixed by hand (title): The title left out our team; the ticket page and the reader say Lumberjacks.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The title left out our team; the ticket page and the reader say Lumberjacks.', jsonb_build_object('title', title)
  from public.club_events where id = '9c1f250c-9f2c-4eff-ab85-13de43b81cab'
    and title = 'Hockey vs Alexandria Blizzard';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set title = 'Lumberjacks Hockey vs Alexandria Blizzard' where id = '9c1f250c-9f2c-4eff-ab85-13de43b81cab'
    and title = 'Hockey vs Alexandria Blizzard';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-30 Hockey vs Alexandria Blizzard
-- Fixed by hand (title): The title left out our team; the ticket page and the reader say Lumberjacks.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The title left out our team; the ticket page and the reader say Lumberjacks.', jsonb_build_object('title', title)
  from public.club_events where id = '5d1d32cc-5f72-43d5-97c1-ca4f886316d4'
    and title = 'Hockey vs Alexandria Blizzard';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set title = 'Lumberjacks Hockey vs Alexandria Blizzard' where id = '5d1d32cc-5f72-43d5-97c1-ca4f886316d4'
    and title = 'Hockey vs Alexandria Blizzard';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-02-26 Hockey vs Alexandria Blizzard
-- Fixed by hand (title): The title left out our team; the ticket page and the reader say Lumberjacks.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The title left out our team; the ticket page and the reader say Lumberjacks.', jsonb_build_object('title', title)
  from public.club_events where id = '14306314-4ce9-45cf-842b-82e1bd601851'
    and title = 'Hockey vs Alexandria Blizzard';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set title = 'Lumberjacks Hockey vs Alexandria Blizzard' where id = '14306314-4ce9-45cf-842b-82e1bd601851'
    and title = 'Hockey vs Alexandria Blizzard';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Map pins. The same points are in sources/ now, so spots.py gives them each morning.

-- 2027-01-02 Saint Mary's Basketball vs CSB
-- Fixed by hand (lat, lng): The pin was on Terrace Lane, a mile from Saint Mary's campus.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The pin was on Terrace Lane, a mile from Saint Mary''s campus.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = 'f28fc06e-9720-4f42-a41a-c1fb0ad3aaaa'
    and lat = 44.04544 and lng = -91.67337 and location = 'David R. Theis Arena, Winona';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '44.04475', lng = '-91.69614' where id = 'f28fc06e-9720-4f42-a41a-c1fb0ad3aaaa'
    and lat = 44.04544 and lng = -91.67337 and location = 'David R. Theis Arena, Winona';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-05 River Lakes Girls Hockey vs Hutchinson · JV
-- Fixed by hand (lat, lng): Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = 'c6ad51cc-a2e1-45f3-aead-8b944537e87c'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.36528', lng = '-94.71031' where id = 'c6ad51cc-a2e1-45f3-aead-8b944537e87c'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-05 River Lakes Girls Hockey vs Hutchinson
-- Fixed by hand (lat, lng): Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = 'd9d4aec2-06fd-4fac-a757-f4d24ab044d1'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.36528', lng = '-94.71031' where id = 'd9d4aec2-06fd-4fac-a757-f4d24ab044d1'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-07 River Lakes Girls Hockey vs Chisago Lakes
-- Fixed by hand (lat, lng): Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = 'a716e49e-d226-4663-a14c-9b5071c397dd'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.36528', lng = '-94.71031' where id = 'a716e49e-d226-4663-a14c-9b5071c397dd'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-12 C Squad Wrestling Triangular · C-squad
-- Fixed by hand (lat, lng): The pin was at the high school, not the middle school.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The pin was at the high school, not the middle school.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = '79698814-50ff-4c8d-bcb5-cd1b11a383d6'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School West Gym';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.59261', lng = '-94.15154' where id = '79698814-50ff-4c8d-bcb5-cd1b11a383d6'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School West Gym';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-12 River Lakes Girls Hockey vs Willmar · JV
-- Fixed by hand (lat, lng): Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = 'a37d5052-4915-481b-9848-8710ed3ace9a'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.36528', lng = '-94.71031' where id = 'a37d5052-4915-481b-9848-8710ed3ace9a'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-12 River Lakes Girls Hockey vs Willmar
-- Fixed by hand (lat, lng): Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = 'dc4dd240-d838-44cb-a273-b8d8e814038d'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.36528', lng = '-94.71031' where id = 'dc4dd240-d838-44cb-a273-b8d8e814038d'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-14 Sauk Rapids Boys Basketball vs North · 8th
-- Fixed by hand (lat, lng): The pin was at the high school, not the middle school.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The pin was at the high school, not the middle school.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = '4e3646c8-0da1-4cff-b4e7-5561f3a71c4f'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School Center Gym';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.59261', lng = '-94.15154' where id = '4e3646c8-0da1-4cff-b4e7-5561f3a71c4f'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School Center Gym';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-16 Bethel Hockey vs CSB
-- Fixed by hand (location, lat, lng): Bethel's hockey rink is at the National Sports Center in Blaine, not on its Arden Hills campus.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Bethel''s hockey rink is at the National Sports Center in Blaine, not on its Arden Hills campus.', jsonb_build_object('location', location, 'lat', lat, 'lng', lng)
  from public.club_events where id = '9c943b63-524d-432d-9a21-7405cc5f4747'
    and location = 'Bethel University Arena, National Sports Center, Arden Hills' and lat = 45.05824 and lng = -93.16219;
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set location = 'Bethel University Arena, National Sports Center, Blaine', lat = '45.1575', lng = '-93.22593' where id = '9c943b63-524d-432d-9a21-7405cc5f4747'
    and location = 'Bethel University Arena, National Sports Center, Arden Hills' and lat = 45.05824 and lng = -93.16219;
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-19 River Lakes Girls Hockey vs Fergus Falls · JV
-- Fixed by hand (lat, lng): Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = 'e892e962-ecea-4a51-b4de-77d38e52c5af'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.36528', lng = '-94.71031' where id = 'e892e962-ecea-4a51-b4de-77d38e52c5af'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-19 River Lakes Girls Hockey vs Fergus Falls
-- Fixed by hand (lat, lng): Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = 'eed10ada-335b-4f47-8fb6-7ecef7bbe870'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.36528', lng = '-94.71031' where id = 'eed10ada-335b-4f47-8fb6-7ecef7bbe870'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-21 Sauk Rapids Boys Basketball vs Willmar · 7th
-- Fixed by hand (lat, lng): The pin was at the high school, not the middle school.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The pin was at the high school, not the middle school.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = 'c5e64b9c-4cc1-4cac-9e77-eae8da5e923a'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School Center Gym';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.59261', lng = '-94.15154' where id = 'c5e64b9c-4cc1-4cac-9e77-eae8da5e923a'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School Center Gym';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-21 Sauk Rapids Boys Basketball vs Willmar · 7th, Game 2
-- Fixed by hand (lat, lng): The pin was at the high school, not the middle school.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The pin was at the high school, not the middle school.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = 'a13469ce-bad9-4227-a2d3-df105cfeb6c5'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School East Gym';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.59261', lng = '-94.15154' where id = 'a13469ce-bad9-4227-a2d3-df105cfeb6c5'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School East Gym';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-22 Sauk Rapids Boys Basketball vs Sartell · 8th
-- Fixed by hand (lat, lng): The pin was at the high school, not the middle school.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The pin was at the high school, not the middle school.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = '9d7c41a6-7bfa-4cfc-9868-379709160d43'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School East Gym';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.59261', lng = '-94.15154' where id = '9d7c41a6-7bfa-4cfc-9868-379709160d43'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School East Gym';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-23 River Lakes Girls Hockey vs Minnesota River · JV
-- Fixed by hand (lat, lng): Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = '34961581-018f-436f-b797-22986cabf67e'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.36528', lng = '-94.71031' where id = '34961581-018f-436f-b797-22986cabf67e'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-23 River Lakes Girls Hockey vs Minnesota River
-- Fixed by hand (lat, lng): Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = '9560a94f-4961-4448-8a9e-a07e251ae6a7'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.36528', lng = '-94.71031' where id = '9560a94f-4961-4448-8a9e-a07e251ae6a7'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-26 Sauk Rapids Boys Basketball vs Sartell · 7th
-- Fixed by hand (lat, lng): The pin was at the high school, not the middle school.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The pin was at the high school, not the middle school.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = 'c757568a-4cd5-4d85-83b3-df19072a90a4'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School Center Gym';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.59261', lng = '-94.15154' where id = 'c757568a-4cd5-4d85-83b3-df19072a90a4'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School Center Gym';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-26 River Lakes Girls Hockey vs St. Cloud · JV
-- Fixed by hand (lat, lng): Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = '92fd1d10-a00c-45f4-b3fb-fb0217a3bcd6'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.36528', lng = '-94.71031' where id = '92fd1d10-a00c-45f4-b3fb-fb0217a3bcd6'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-26 River Lakes Girls Hockey vs St. Cloud
-- Fixed by hand (lat, lng): Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = '78845826-9666-452c-8b80-40236ae16dff'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.36528', lng = '-94.71031' where id = '78845826-9666-452c-8b80-40236ae16dff'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-28 Sauk Rapids Boys Basketball vs Discovery · 8th
-- Fixed by hand (lat, lng): The pin was at the high school, not the middle school.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The pin was at the high school, not the middle school.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = '80db5a62-bbbe-4074-bf14-e914d028ba50'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School Center Gym';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.59261', lng = '-94.15154' where id = '80db5a62-bbbe-4074-bf14-e914d028ba50'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School Center Gym';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-28 River Lakes Girls Hockey vs Alexandria · JV
-- Fixed by hand (lat, lng): Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = '0efe19a4-2ee0-4b74-965f-322ebaae46ee'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.36528', lng = '-94.71031' where id = '0efe19a4-2ee0-4b74-965f-322ebaae46ee'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-28 River Lakes Girls Hockey vs Alexandria
-- Fixed by hand (lat, lng): Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Koronis Civic Arena is in Paynesville; the pin was at ROCORI High School.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = '26e1c4d8-1c7c-402b-9fd1-faef5a9688d9'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.36528', lng = '-94.71031' where id = '26e1c4d8-1c7c-402b-9fd1-faef5a9688d9'
    and lat = 45.46426 and lng = -94.4285 and location = 'Koronis Civic Arena';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-01-29 Saint Mary's Hockey vs SJU
-- Fixed by hand (lat, lng): The pin was on Terrace Lane, a mile from Saint Mary's campus.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The pin was on Terrace Lane, a mile from Saint Mary''s campus.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = 'e9946f06-ff19-40b1-ae6c-5e7537b1c26f'
    and lat = 44.04544 and lng = -91.67337 and location = 'SMU Ice Arena, Winona';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '44.04475', lng = '-91.69614' where id = 'e9946f06-ff19-40b1-ae6c-5e7537b1c26f'
    and lat = 44.04544 and lng = -91.67337 and location = 'SMU Ice Arena, Winona';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-02-01 Sauk Rapids Boys Basketball vs South · 7th
-- Fixed by hand (lat, lng): The pin was at the high school, not the middle school.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The pin was at the high school, not the middle school.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = '160e8ad0-1d2f-496f-88a8-2f1e0aa7d713'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School Center Gym';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.59261', lng = '-94.15154' where id = '160e8ad0-1d2f-496f-88a8-2f1e0aa7d713'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School Center Gym';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-02-02 Sauk Rapids Boys Basketball vs Forestview · 8th
-- Fixed by hand (lat, lng): The pin was at the high school, not the middle school.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The pin was at the high school, not the middle school.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = '6245f822-6e2b-42ba-bd3f-e9507c06106f'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School Center Gym';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.59261', lng = '-94.15154' where id = '6245f822-6e2b-42ba-bd3f-e9507c06106f'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School Center Gym';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-02-08 CLC Wrestling Championship · C-squad
-- Fixed by hand (lat, lng): The pin was at Willmar High School, not the middle school.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The pin was at Willmar High School, not the middle school.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = '3cbfb90f-08f3-4b29-b55c-9d42dfeda840'
    and lat = 45.15059 and lng = -95.00156 and location = 'Willmar Middle School Main Gym';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.11218', lng = '-95.03929' where id = '3cbfb90f-08f3-4b29-b55c-9d42dfeda840'
    and lat = 45.15059 and lng = -95.00156 and location = 'Willmar Middle School Main Gym';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-02-09 Sauk Rapids Boys Basketball vs North · 7th
-- Fixed by hand (lat, lng): The pin was at the high school, not the middle school.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The pin was at the high school, not the middle school.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = 'f4d8b60b-c6bc-4626-9167-cb7b53d627c7'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School East Gym';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.59261', lng = '-94.15154' where id = 'f4d8b60b-c6bc-4626-9167-cb7b53d627c7'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School East Gym';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-02-11 Sauk Rapids Boys Basketball vs Willmar · 8th
-- Fixed by hand (lat, lng): The pin was at the high school, not the middle school.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The pin was at the high school, not the middle school.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = '3abcaaeb-1ce8-44e6-882b-4e0825185da8'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.59261', lng = '-94.15154' where id = '3abcaaeb-1ce8-44e6-882b-4e0825185da8'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-02-11 Sauk Rapids Boys Basketball vs Willmar · 8th, Game 2
-- Fixed by hand (lat, lng): The pin was at the high school, not the middle school.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The pin was at the high school, not the middle school.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = '4d93e89e-3ad7-4843-a3c8-9df505cdc2c9'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.59261', lng = '-94.15154' where id = '4d93e89e-3ad7-4843-a3c8-9df505cdc2c9'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-02-16 Sauk Rapids Boys Basketball vs Discovery · 7th
-- Fixed by hand (lat, lng): The pin was at the high school, not the middle school.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The pin was at the high school, not the middle school.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = '6549a2cc-ca6b-4fdc-a7db-cc5e22b575ce'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School Center Gym';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.59261', lng = '-94.15154' where id = '6549a2cc-ca6b-4fdc-a7db-cc5e22b575ce'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School Center Gym';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-02-20 Bethel Basketball vs CSB
-- Fixed by hand (lat, lng): The pin was off Bethel's campus.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The pin was off Bethel''s campus.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = 'fcf68e52-d8b7-4ff5-9652-de2468a6effb'
    and lat = 45.03382 and lng = -93.16755 and location = 'Robertson Center Gymnasium, Arden Hills';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.05833', lng = '-93.1625' where id = 'fcf68e52-d8b7-4ff5-9652-de2468a6effb'
    and lat = 45.03382 and lng = -93.16755 and location = 'Robertson Center Gymnasium, Arden Hills';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-02-24 Sauk Rapids Boys Basketball vs South · 8th
-- Fixed by hand (lat, lng): The pin was at the high school, not the middle school.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The pin was at the high school, not the middle school.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = 'b0cbdf41-fdc9-4646-91c8-b49c3786378a'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School Center Gym';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.59261', lng = '-94.15154' where id = 'b0cbdf41-fdc9-4646-91c8-b49c3786378a'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School Center Gym';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2027-02-25 Sauk Rapids Boys Basketball vs Forestview · 7th
-- Fixed by hand (lat, lng): The pin was at the high school, not the middle school.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The pin was at the high school, not the middle school.', jsonb_build_object('lat', lat, 'lng', lng)
  from public.club_events where id = '45b1cf28-9a65-4253-9870-b0d3723f0b8d'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School Center Gym';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set lat = '45.59261', lng = '-94.15154' where id = '45b1cf28-9a65-4253-9870-b0d3723f0b8d'
    and lat = 45.60967 and lng = -94.12642 and location = 'Sauk Rapids-Rice Middle School Center Gym';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- The Paynesville co-op had Paynesville's logo and no color, so its card had none: the color team paynesville has.
update public.teams set color = '#007A00' where id = 'paynesville-area-evw' and color is null and colors is null;
