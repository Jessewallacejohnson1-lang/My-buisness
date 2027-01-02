-- The January data audit's fixes (BP app docs/plans/data-audit-2027-01; Jesse's yes, 2027-01-01). Each value was read
-- from its source by two checks. The Friday hours of 17 Places come in a file of their own, from Jan 2: on New Year's
-- Day those shops were closed.

-- 1. Events

-- Fixed by hand (signups_closed_by): The folk school lists it as sold out.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The folk school lists it as sold out.', jsonb_build_object('signups_closed_by', signups_closed_by)
  from public.club_events where id = '3e5f9152-0314-42c8-894a-b868ecf06ced';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set signups_closed_by = 'listing' where id = '3e5f9152-0314-42c8-894a-b868ecf06ced';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (signups_closed_by, lat, lng): The folk school lists it as sold out; the pin is Milk & Honey Ciders' own.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The folk school lists it as sold out; the pin is Milk & Honey Ciders'' own.', jsonb_build_object('signups_closed_by', signups_closed_by, 'lat', lat, 'lng', lng)
  from public.club_events where id = 'c418ca46-5ef7-4f5b-a626-9e2a0ff05394';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set signups_closed_by = 'listing', lat = 45.560485, lng = -94.352052 where id = 'c418ca46-5ef7-4f5b-a626-9e2a0ff05394';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (source_url): The saved page is gone; this is the meet's page now.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The saved page is gone; this is the meet''s page now.', jsonb_build_object('source_url', source_url)
  from public.club_events where id = '893d3781-0b31-41ef-9876-41a4d7ef57b0';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_url = 'https://gobound.com/direct/comps/h20261218072017498125f9c3dd8b649/show' where id = '893d3781-0b31-41ef-9876-41a4d7ef57b0';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (source_url): The saved page is gone.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The saved page is gone.', jsonb_build_object('source_url', source_url)
  from public.club_events where id = '7cbea9db-bba6-4d6d-bd90-df3e242d1de9';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_url = 'https://mcbrunopress.com/workshops-3' where id = '7cbea9db-bba6-4d6d-bd90-df3e242d1de9';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (source_url): The saved page is gone.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The saved page is gone.', jsonb_build_object('source_url', source_url)
  from public.club_events where id = '47a618d0-6e7f-48df-aebb-e3e4ceb1f72e';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_url = 'https://mcbrunopress.com/typewriter-late-nighter' where id = '47a618d0-6e7f-48df-aebb-e3e4ceb1f72e';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (source_url, start_time, end_at, all_day): The shop's page gives 10 AM to 2:30 PM.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The shop''s page gives 10 AM to 2:30 PM.', jsonb_build_object('source_url', source_url, 'start_time', start_time, 'end_at', end_at, 'all_day', all_day)
  from public.club_events where id = '030190a1-596d-4725-bbfb-1fa98f8ce9ce';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_url = 'https://mcbrunopress.com/workshops-3', start_time = '10 AM', end_at = '2027-03-27T14:30:00-05:00', all_day = false where id = '030190a1-596d-4725-bbfb-1fa98f8ce9ce';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (start_time): The visual arts page gives the reception 1 to 3 PM.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The visual arts page gives the reception 1 to 3 PM.', jsonb_build_object('start_time', start_time)
  from public.club_events where id = '295c27fe-da69-40f8-8c10-ba468531c275';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set start_time = '1 PM' where id = '295c27fe-da69-40f8-8c10-ba468531c275';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (start_time, end_at): The music department's page gives 6 PM, no end.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The music department''s page gives 6 PM, no end.', jsonb_build_object('start_time', start_time, 'end_at', end_at)
  from public.club_events where id = '6d951aa3-7e28-47c6-b065-8922a73fa781';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set start_time = '6 PM', end_at = null where id = '6d951aa3-7e28-47c6-b065-8922a73fa781';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (start_time, end_at): The music department's page gives 7 to 9 PM.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The music department''s page gives 7 to 9 PM.', jsonb_build_object('start_time', start_time, 'end_at', end_at)
  from public.club_events where id = 'a9ddf725-5dff-4e22-854d-aaf7cca0956e';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set start_time = '7 PM', end_at = '2027-02-19T21:00:00-06:00' where id = 'a9ddf725-5dff-4e22-854d-aaf7cca0956e';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (end_at): The city catalog gives 6 to 7 PM; each later week has its own card.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The city catalog gives 6 to 7 PM; each later week has its own card.', jsonb_build_object('end_at', end_at)
  from public.club_events where id = '89946524-1d9f-49c7-8048-e51931dec66d';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set end_at = '2027-03-02T19:00:00-06:00' where id = '89946524-1d9f-49c7-8048-e51931dec66d';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (end_at): The folk school's page gives 1 to 3:30 PM.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The folk school''s page gives 1 to 3:30 PM.', jsonb_build_object('end_at', end_at)
  from public.club_events where id = '8e291828-07c1-417f-8f28-f8df61c6ef21';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set end_at = '2027-03-28T15:30:00-05:00' where id = '8e291828-07c1-417f-8f28-f8df61c6ef21';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (end_at): The meet's last day is its whole day, not its first hour.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The meet''s last day is its whole day, not its first hour.', jsonb_build_object('end_at', end_at)
  from public.club_events where id = 'a6406e5f-2d01-4900-ac51-fa69e848c8ca';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set end_at = '2027-03-14T00:00:00-06:00' where id = 'a6406e5f-2d01-4900-ac51-fa69e848c8ca';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (end_at): The meet's last day is its whole day, not its first hour.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The meet''s last day is its whole day, not its first hour.', jsonb_build_object('end_at', end_at)
  from public.club_events where id = 'c45a7fcf-0d14-4c9e-a9f4-4d1ab7c9b516';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set end_at = '2027-02-28T00:00:00-06:00' where id = 'c45a7fcf-0d14-4c9e-a9f4-4d1ab7c9b516';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (end_at): The meet's last day is its whole day, not its first hour.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The meet''s last day is its whole day, not its first hour.', jsonb_build_object('end_at', end_at)
  from public.club_events where id = '2aa4076e-1761-4f87-821e-171e7fe22b32';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set end_at = '2027-02-27T00:00:00-06:00' where id = '2aa4076e-1761-4f87-821e-171e7fe22b32';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (end_at): The meet's last day is its whole day, not its first hour.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The meet''s last day is its whole day, not its first hour.', jsonb_build_object('end_at', end_at)
  from public.club_events where id = '807dec4c-1d63-4a7d-b134-dc7c4eacd0fa';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set end_at = '2027-02-21T00:00:00-06:00' where id = '807dec4c-1d63-4a7d-b134-dc7c4eacd0fa';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (start_time, all_day): The campus calendar gives 4:30 PM.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The campus calendar gives 4:30 PM.', jsonb_build_object('start_time', start_time, 'all_day', all_day)
  from public.club_events where id = '8b3a1402-53cf-45cb-bfed-1697b92f2dcb';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set start_time = '4:30 PM', all_day = false where id = '8b3a1402-53cf-45cb-bfed-1697b92f2dcb';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (start_time, all_day): The campus calendar gives 4 PM.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The campus calendar gives 4 PM.', jsonb_build_object('start_time', start_time, 'all_day', all_day)
  from public.club_events where id = '020f2503-9a21-45bf-a612-4a885b91edbb';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set start_time = '4 PM', all_day = false where id = '020f2503-9a21-45bf-a612-4a885b91edbb';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (meet_teams): Both colleges' meet, on one card.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Both colleges'' meet, on one card.', jsonb_build_object('meet_teams', meet_teams)
  from public.club_events where id = 'c0665c5e-80d9-4c01-b7be-0d37f7344490';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set meet_teams = array['saint-benedict', 'saint-johns'] where id = 'c0665c5e-80d9-4c01-b7be-0d37f7344490';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Taken out (other), kept c0665c5e: The same alumni meet, listed by both colleges.
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as c0665c5e. By hand, other: The same alumni meet, listed by both colleges.', jsonb_build_object('status', status)
from public.club_events where id = 'b18a4ea8-51da-4459-9d1e-d2b2032346a3';
update public.club_events set status = 'rejected', review_reason = 'other' where id = 'b18a4ea8-51da-4459-9d1e-d2b2032346a3';

-- 2. Shows that play more than once

insert into public.event_parts (event_id, title, starts_at, source_url, source_line)
select v.* from (values
  ('00e3cc59-566a-471a-b8fe-d306939aaccf'::uuid, '1:30 PM show', '2027-01-15T13:30:00-06:00'::timestamptz, 'https://paramountarts.org/event/folsomprisonexperience/', 'Fri, Jan 15, 2027 · 1:30 pm'),
  ('00e3cc59-566a-471a-b8fe-d306939aaccf'::uuid, '7:30 PM show', '2027-01-15T19:30:00-06:00'::timestamptz, 'https://paramountarts.org/event/folsomprisonexperience/', 'Fri, Jan 15, 2027 · 7:30 pm'),
  ('cc62bb55-8d7d-443e-a818-fcf07553b8b0'::uuid, '1:30 PM show', '2027-01-21T13:30:00-06:00'::timestamptz, 'https://paramountarts.org/event/thetexastenors/', 'Thu, Jan 21, 2027 · 1:30 pm'),
  ('cc62bb55-8d7d-443e-a818-fcf07553b8b0'::uuid, '7:30 PM show', '2027-01-21T19:30:00-06:00'::timestamptz, 'https://paramountarts.org/event/thetexastenors/', 'Thu, Jan 21, 2027 · 7:30 pm'),
  ('5f3dec80-3024-4e8b-9b6a-b4173b24bf85'::uuid, '7:30 PM show', '2027-01-29T19:30:00-06:00'::timestamptz, 'https://paramountarts.org/event/comefromaway/', 'Fri, Jan 29, 2027 · 7:30 pm'),
  ('5f3dec80-3024-4e8b-9b6a-b4173b24bf85'::uuid, '2 PM show', '2027-01-30T14:00:00-06:00'::timestamptz, 'https://paramountarts.org/event/comefromaway/', 'Sat, Jan 30, 2027 · 2:00 pm'),
  ('5f3dec80-3024-4e8b-9b6a-b4173b24bf85'::uuid, '2 PM show', '2027-01-31T14:00:00-06:00'::timestamptz, 'https://paramountarts.org/event/comefromaway/', 'Sun, Jan 31, 2027 · 2:00 pm'),
  ('5f3dec80-3024-4e8b-9b6a-b4173b24bf85'::uuid, 'ASL interpreted show', '2027-02-05T19:30:00-06:00'::timestamptz, 'https://paramountarts.org/event/comefromaway/', 'Fri, Feb 5, 2027 · 7:30 pm (ASL interpreted)'),
  ('5f3dec80-3024-4e8b-9b6a-b4173b24bf85'::uuid, '2 PM show', '2027-02-06T14:00:00-06:00'::timestamptz, 'https://paramountarts.org/event/comefromaway/', 'Sat, Feb 6, 2027 · 2:00 pm'),
  ('5f3dec80-3024-4e8b-9b6a-b4173b24bf85'::uuid, '2 PM show', '2027-02-07T14:00:00-06:00'::timestamptz, 'https://paramountarts.org/event/comefromaway/', 'Sun, Feb 7, 2027 · 2:00 pm'),
  ('5f3dec80-3024-4e8b-9b6a-b4173b24bf85'::uuid, '1:30 PM show', '2027-02-11T13:30:00-06:00'::timestamptz, 'https://paramountarts.org/event/comefromaway/', 'Thu, Feb 11, 2027 · 1:30 pm'),
  ('5f3dec80-3024-4e8b-9b6a-b4173b24bf85'::uuid, '7:30 PM show', '2027-02-12T19:30:00-06:00'::timestamptz, 'https://paramountarts.org/event/comefromaway/', 'Fri, Feb 12, 2027 · 7:30 pm'),
  ('5f3dec80-3024-4e8b-9b6a-b4173b24bf85'::uuid, '7:30 PM show', '2027-02-13T19:30:00-06:00'::timestamptz, 'https://paramountarts.org/event/comefromaway/', 'Sat, Feb 13, 2027 · 7:30 pm'),
  ('5f3dec80-3024-4e8b-9b6a-b4173b24bf85'::uuid, '2 PM show', '2027-02-14T14:00:00-06:00'::timestamptz, 'https://paramountarts.org/event/comefromaway/', 'Sun, Feb 14, 2027 · 2:00 pm')
) as v(event_id, title, starts_at, source_url, source_line)
where exists (select 1 from public.club_events e where e.id = v.event_id)
on conflict do nothing;

-- 3. Sal's Bingo Night, four Tuesdays its calendar lists

insert into public.club_events (title, description, event_date, start_time, end_at, all_day, location, lat, lng, price, ages,
  category, kind, interests, importance, place_entry_id, source_name, source_uid, source_url, shows_from, status)
select 'Bingo Night', v.about, v.day, '6:30 PM', v.ends, false, 'Sal''s Bar and Grill', e.lat, e.lng, '$15 a packet, 11 games', e.ages,
  e.category, e.kind, e.interests, e.importance, e.place_entry_id, e.source_name, v.uid, v.url, v.day - 14, 'approved'
from public.club_events e, (values
  ('2027-01-05'::date, '2027-01-05T20:00:00-06:00'::timestamptz, '573-1799173800-1799179200@salsbarstjoe.com', 'https://salsbarstjoe.com/event/bingo-night-21/', 'Bingo at Sal''s, every Tuesday night. A packet covers 11 games, and games 1 and 6 each have a guaranteed $500 winner. Proceeds go to Cathedral High School athletics.'),
  ('2027-01-12'::date, '2027-01-12T20:00:00-06:00'::timestamptz, '571-1799778600-1799784000@salsbarstjoe.com', 'https://salsbarstjoe.com/event/bingo-night-6/', 'Bingo at Sal''s, every Tuesday night. A packet covers 11 games, and games 1 and 6 each have a guaranteed $500 winner. Proceeds go to Waite Park Babe Ruth baseball and softball.'),
  ('2027-01-19'::date, '2027-01-19T20:00:00-06:00'::timestamptz, '575-1800383400-1800388800@salsbarstjoe.com', 'https://salsbarstjoe.com/event/bingo-night-22/', 'Bingo at Sal''s, every Tuesday night. A packet covers 11 games, and games 1 and 6 each have a guaranteed $500 winner. Proceeds go to Waite Park Babe Ruth baseball and softball.'),
  ('2027-01-26'::date, '2027-01-26T20:00:00-06:00'::timestamptz, '578-1800988200-1800993600@salsbarstjoe.com', 'https://salsbarstjoe.com/event/bingo-night-23/', 'Bingo at Sal''s, every Tuesday night. A packet covers 11 games, and games 1 and 6 each have a guaranteed $500 winner. Proceeds go to Waite Park Babe Ruth baseball and softball.')
) as v(day, ends, uid, url, about)
where e.id = '153cca15-2c22-48b5-8eff-b29dff9e6aff'
  and not exists (select 1 from public.club_events x where x.place_entry_id = e.place_entry_id and x.event_date = v.day
                  and x.title ilike '%bingo%')
on conflict do nothing;

-- 4. Games: the finals the state league posted, home team first

update public.club_events e set final_score = array[v.home, v.away] from (values
  ('936ba405-a574-4841-87e1-85995fca08e5'::uuid, 73, 45),
  ('29681bc7-d5f9-446d-b742-8fc8781ce841'::uuid, 62, 46),
  ('b11c740d-8c0b-4483-ade4-6fbdf95c7848'::uuid, 2, 10),
  ('fe7bf716-9daf-40e8-8d20-13f567cdc6cb'::uuid, 4, 0),
  ('fda160ca-0a59-490c-9f1e-10aee827d60a'::uuid, 73, 37),
  ('bdfe6ed1-7d77-4a64-b0d9-3c1e662690bd'::uuid, 1, 5),
  ('ba199c7e-2086-4411-8024-da6b00630993'::uuid, 58, 61),
  ('b61d9b62-6bbb-4971-9040-8e186d6c5c05'::uuid, 8, 2),
  ('c68e3efe-9786-43c7-8f07-34fb00575fb7'::uuid, 4, 1),
  ('7daa795a-62ec-4180-a607-b2980f1f2808'::uuid, 2, 3),
  ('97fcc428-db3f-477d-90ef-beea7865820e'::uuid, 1, 2),
  ('342fb71c-974f-40ff-84d8-a07ab6da6e5c'::uuid, 5, 0),
  ('8f0b1c20-ac85-4368-a2ec-ef38b74e19a7'::uuid, 80, 97),
  ('fd357d14-fdd5-4877-a0e6-7f2aff188041'::uuid, 118, 63),
  ('82aee005-0a10-4787-b59a-4db1bc91b254'::uuid, 106, 74)
) as v(id, home, away) where e.id = v.id and e.final_score is null;

-- 5. News

-- Fixed by hand (title, blurb, ends_on): Krewe's own flyer; the card left as the break began.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: Krewe''s own flyer; the card left as the break began.', jsonb_build_object('title', title, 'blurb', blurb, 'ends_on', ends_on)
from public.board_items where id = '68f25e16-c335-4b25-8b53-a7ba2d72429e';
update public.board_items set title = 'Krewe closed Jan 4 to 12', blurb = 'Brunch Sunday, Jan 3, 10 to 2. Reopens Wednesday, Jan 13.', ends_on = '2027-01-12' where id = '68f25e16-c335-4b25-8b53-a7ba2d72429e';

-- Fixed by hand (title, blurb): The district's flyer names the nights.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: The district''s flyer names the nights.', jsonb_build_object('title', title, 'blurb', blurb)
from public.board_items where id = '701de5c0-bb46-4511-9d71-68809113c804';
update public.board_items set title = 'Enrollment Nights start Jan 12', blurb = 'Kennedy: Jan 27, 4 to 5:30 PM. Preschool signs up online from Feb 2.' where id = '701de5c0-bb46-4511-9d71-68809113c804';

-- Fixed by hand (blurb, ends_on): It starts Jan 2 and runs to March 1.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: It starts Jan 2 and runs to March 1.', jsonb_build_object('blurb', blurb, 'ends_on', ends_on)
from public.board_items where id = '4bf190d0-98d8-46dc-abaa-ef97a17bc775';
update public.board_items set blurb = 'Grade 6 and up, Jan 2 to March 1, at any Great River library or online.', ends_on = '2027-03-01' where id = '4bf190d0-98d8-46dc-abaa-ef97a17bc775';

-- Fixed by hand (blurb, ends_on): The Sisters' page gives the day it is back.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: The Sisters'' page gives the day it is back.', jsonb_build_object('blurb', blurb, 'ends_on', ends_on)
from public.board_items where id = 'e62da4fd-f35d-47c6-8eb5-bc92885d5a88';
update public.board_items set blurb = 'The Gathering Place Mass is back Sunday, Jan 24.', ends_on = '2027-01-23' where id = 'e62da4fd-f35d-47c6-8eb5-bc92885d5a88';

-- Fixed by hand (source_url): The saved page is gone.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: The saved page is gone.', jsonb_build_object('source_url', source_url)
from public.board_items where id = '9326cdd8-e274-434a-864c-a0cd562e4819';
update public.board_items set source_url = 'https://www.stcloudlive.com/sports/prep/boys-basketball-roundup-rocoris-balanced-attack-too-much-for-north-branch-to-handle' where id = '9326cdd8-e274-434a-864c-a0cd562e4819';

-- Fixed by hand (place_entry_id): Amcon is closed in the app; TCC Materials is the open Place.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: Amcon is closed in the app; TCC Materials is the open Place.', jsonb_build_object('place_entry_id', place_entry_id)
from public.board_items where id = '16a3ab1e-95c8-491d-9518-be8678d92117';
update public.board_items set place_entry_id = 'tcc-materials' where id = '16a3ab1e-95c8-491d-9518-be8678d92117';

-- Fixed by hand (title, blurb): The title was cut off.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: The title was cut off.', jsonb_build_object('title', title, 'blurb', blurb)
from public.board_items where id = '50a24db5-8d23-4c49-8d64-01df491bd931';
update public.board_items set title = 'CSB and SJU libraries closed to Jan 3', blurb = 'Open again Monday, Jan 4, 8 AM to 4:30 PM.' where id = '50a24db5-8d23-4c49-8d64-01df491bd931';

-- Fixed by hand (title, blurb): The title did not say what it is.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: The title did not say what it is.', jsonb_build_object('title', title, 'blurb', blurb)
from public.board_items where id = '00e575f8-5b67-479c-a266-2da0a740d9c3';
update public.board_items set title = 'Hemker Zoo opens May 1', blurb = 'Season passes are on sale now.' where id = '00e575f8-5b67-479c-a266-2da0a740d9c3';

-- Fixed by hand (title): The title did not say whose tours.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: The title did not say whose tours.', jsonb_build_object('title', title)
from public.board_items where id = '170351fd-3e83-48ff-8b93-ed530643db0c';
update public.board_items set title = 'Jeanne B''s tours open to book' where id = '170351fd-3e83-48ff-8b93-ed530643db0c';

-- Fixed by hand (title, blurb): It closes for four hours, not the day.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: It closes for four hours, not the day.', jsonb_build_object('title', title, 'blurb', blurb)
from public.board_items where id = 'ee539a92-3294-4693-aeb9-cefbcaafa57c';
update public.board_items set title = 'The La closed 5 to 9 PM on Jan 8', blurb = 'Private holiday party.' where id = 'ee539a92-3294-4693-aeb9-cefbcaafa57c';

-- Fixed by hand (title, blurb): The title was cut off.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: The title was cut off.', jsonb_build_object('title', title, 'blurb', blurb)
from public.board_items where id = 'df9662f5-f1da-4acb-bf45-513fa737e0fe';
update public.board_items set title = 'No Quarryview preschool Feb 2', blurb = 'Parent-teacher conferences. ECFE classes run as usual.' where id = 'df9662f5-f1da-4acb-bf45-513fa737e0fe';

-- Put back by hand: The copy kept has left the feed; the county takes sign-ups to Feb 28.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand, put back: The copy kept has left the feed; the county takes sign-ups to Feb 28.', jsonb_build_object('status', status)
from public.board_items where id = 'c6693071-d59d-4149-a349-98aba79efe3e';
update public.board_items set status = 'published' where id = 'c6693071-d59d-4149-a349-98aba79efe3e';

-- The lawmakers' town hall, on the Community tab alone, as local politics is (Jesse, 2026-12-31).
insert into public.board_items (title, blurb, category, source_name, source_url, tier, status, published_at, fetched_at,
  ends_on, place_entry_id, newsroom, importance)
select 'State lawmakers'' town hall Jan 4', '6 PM at the St. Cloud library, for Senate District 14, which includes St. Joseph.',
  'announcement', 'KNSI', v.url, '1.5', 'community', now(), now(), '2027-01-04', 'knsi', true, 2
from (values ('https://knsiradio.com/2026/12/28/st-cloud-legislators-to-host-town-hall-january-4th-ahead-of-2027-session/')) as v(url)
where exists (select 1 from public.board_items x where x.place_entry_id = 'knsi')
  and not exists (select 1 from public.board_items x where x.source_url = v.url);

-- 6. Groups: the days and hours their own pages give

update public.clubs set calendar = '[{"day": "2027-01-06", "time": null, "what": "Meeting", "where": "Sal''s Bar and Grill", "away": false}, {"day": "2027-01-19", "time": "18:00", "what": "Meeting", "where": "Lions Building, Millstream Park", "away": false}, {"day": "2027-02-02", "time": "18:00", "what": "Meeting", "where": "Lions Building, Millstream Park", "away": false}, {"day": "2027-02-16", "time": "18:00", "what": "Meeting", "where": "Lions Building, Millstream Park", "away": false}, {"day": "2027-03-02", "time": "18:00", "what": "Meeting", "where": "Lions Building, Millstream Park", "away": false}, {"day": "2027-03-16", "time": "18:00", "what": "Meeting", "where": "Lions Building, Millstream Park", "away": false}, {"day": "2027-04-06", "time": "18:00", "what": "Meeting", "where": "Lions Building, Millstream Park", "away": false}, {"day": "2027-04-20", "time": "18:00", "what": "Meeting", "where": "Lions Building, Millstream Park", "away": false}, {"day": "2027-05-04", "time": "18:00", "what": "Meeting", "where": "Lions Building, Millstream Park", "away": false}, {"day": "2027-05-18", "time": "18:00", "what": "Meeting", "where": "Lions Building, Millstream Park", "away": false}, {"day": "2027-06-01", "time": "18:00", "what": "Meeting", "where": "Lions Building, Millstream Park", "away": false}, {"day": "2027-06-15", "time": "18:00", "what": "Meeting", "where": "Lions Building, Millstream Park", "away": false}, {"day": "2027-07-06", "time": "18:00", "what": "Meeting", "where": "Lions Building, Millstream Park", "away": false}, {"day": "2027-07-20", "time": "18:00", "what": "Meeting", "where": "Lions Building, Millstream Park", "away": false}]'::jsonb where id = '3a17193a-088a-436c-ab59-bba9cb306f3a' and calendar is null;

update public.clubs set schedule = '2nd Mondays at 6 PM', meets = jsonb_set(meets, '{0,time}', '"18:00"')
where id = '9717e374-faf7-4427-87ee-a4b1e25c3c3b' and meets #>> '{0,what}' = 'Meeting' and meets #>> '{0,time}' is null;
update public.clubs set meets = jsonb_set(meets, '{1,months_off}', '[2, 3, 4, 5, 6, 7, 8, 9, 10]')
where id = 'f35de225-31c7-4b42-9f48-65d90bbad23d' and meets #> '{1,days}' = '["thu"]';

-- 7. Places: a winter break is a season that runs over New Year, so the page says "Closed till Jan 13" and opens by itself

update public.places set hours = hours || '{"season": ["02-06", "12-10"]}'::jsonb where id = '63fd93ff-7254-461c-9e64-b7c9169a56ae' and not hours ? 'season';  -- Jupiter Moon

update public.places set hours = hours || '{"season": ["01-14", "12-23"]}'::jsonb where id = '01ed0060-197a-4ce3-bfb4-a15ba1777285' and not hours ? 'season';  -- The Wandering Cow

update public.places set hours = hours || '{"season": ["01-13", "01-02"]}'::jsonb where id = 'fed769b6-ec34-4cc6-bb05-8e7016e79aec' and not hours ? 'season';  -- Flour & Flower

update public.places set hours = hours || '{"season": ["01-08", "01-02"]}'::jsonb where id = 'd2737fe2-749c-4473-8346-35b2c5c774b0' and not hours ? 'season';  -- Joetown Burgers

update public.places set hours = hours || '{"season": ["01-13", "01-03"], "wed": [["17:00", "22:00"]], "thu": [["11:00", "14:00"], ["17:00", "22:00"]], "sun": [["10:00", "14:00"]]}'::jsonb where id = '02280501-5d7d-4c2b-8a6b-2ec671ce9c7c' and not hours ? 'season';  -- Krewe

update public.places set hours = hours || '{"mon": [["08:00", "16:30"]], "tue": [["08:00", "16:30"]], "wed": [["08:00", "16:30"]], "thu": [["08:00", "16:30"]], "fri": [["08:00", "16:30"]]}'::jsonb where id = 'a6556d18-ecfe-4173-bb54-fba87a14fc27';  -- Astech: its site says 8 to 4:30

update public.places set hours = hours || '{"thu": [["08:00", "16:30"]]}'::jsonb where id = '19254127-9a6b-4ed5-a006-ddb360f9e6e4';  -- Minnesota Home Improvements

update public.places set hours = hours || '{"mon": [["09:00", "19:00"]], "tue": [["09:00", "19:00"]], "wed": [["09:00", "19:00"]], "thu": [["09:00", "19:00"]], "fri": [["09:00", "19:00"]], "sat": [["09:00", "15:00"]], "sun": [["10:00", "14:00"]]}'::jsonb where id = '0ad2d330-9895-4735-9ff1-44c8b1d43b31';  -- Coborn's Pharmacy, not the store's hours

update public.places set hours = null where id = 'bf9fa45b-d6f2-4494-9035-6354dd5ff88a';  -- the dog park had City Hall's office hours

update public.places set lat = 45.56179, lon = -94.31603 where id = 'b3a0852d-7381-41af-b2a4-074abaca228f';  -- Police Department

update public.places set lat = 45.56708, lon = -94.30802 where id = '484884fd-04f8-41b9-854e-2df977395443';  -- Adara

update public.places set lat = 45.5767, lon = -94.2893 where id = '5acceae4-ff09-40c7-9c46-e05d2857f018';  -- Hansen

update public.places set address = '5001 Veterans Dr, St. Cloud, MN 56303' where id = '8caa276e-c50a-4be3-b96f-a62d152254bc';  -- Municipal Athletic Complex

update public.places set links = '[{"kind": "facebook", "url": "https://www.facebook.com/546931688721928/"}, {"kind": "website", "url": "https://solarnailsmn.com/"}, {"kind": "instagram", "url": "https://www.instagram.com/solarnailsmn"}]'::jsonb where id = '2b59f99a-f6da-4c3a-86c3-a5b10b1ca8e3';  -- Solar Nails of St Joseph

update public.places set links = '[{"kind": "website", "url": "https://johnkuebelbeckpost328.org/"}]'::jsonb where id = 'b8088f9f-a0b8-44ee-a63c-6242e10fe4d8';  -- John Kuebelbeck American Legion Post 328

update public.places set links = (select jsonb_agg(case when l ->> 'kind' = 'website'
  then jsonb_set(l, '{url}', '"https://fivestarlogistics.com/five-star-transport-solutions/"') else l end) from jsonb_array_elements(links) l)
where entry_id = 'five-star-transport-solutions' and links::text like '%fivestarlogistics.com/"%';
