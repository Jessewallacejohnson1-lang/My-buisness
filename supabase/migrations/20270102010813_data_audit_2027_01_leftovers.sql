-- The January data audit's leftovers (BP app docs/plans/data-audit-2027-01; Jesse's yes, 2027-01-01: "All three").
-- Each value was read from its source by two checks; the Places' hours were read again on their own sites today.

-- 1. Events: prices, clearer titles, and the day a notable Event starts to show

-- Fixed by hand (price): The class's own page gives the price.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The class''s own page gives the price.', jsonb_build_object('price', price)
  from public.club_events where id = 'f65cb077-91ff-481f-ad65-64998101f52c';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set price = '$75' where id = 'f65cb077-91ff-481f-ad65-64998101f52c';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (price): The class's own page gives the price.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The class''s own page gives the price.', jsonb_build_object('price', price)
  from public.club_events where id = '0eb65134-fde1-4a61-bb20-1c5fd60cc47d';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set price = '$75' where id = '0eb65134-fde1-4a61-bb20-1c5fd60cc47d';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (price): The class's own page gives the price.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The class''s own page gives the price.', jsonb_build_object('price', price)
  from public.club_events where id = '40b40895-83d8-4a26-b150-cd36ab1dbe34';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set price = '$75' where id = '40b40895-83d8-4a26-b150-cd36ab1dbe34';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (price): The class's own page gives the price.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The class''s own page gives the price.', jsonb_build_object('price', price)
  from public.club_events where id = '1de4a0e1-00e1-485d-9cd6-93d9127b10b8';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set price = '$105' where id = '1de4a0e1-00e1-485d-9cd6-93d9127b10b8';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (price): The class's own page gives the price.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The class''s own page gives the price.', jsonb_build_object('price', price)
  from public.club_events where id = '8505377b-4141-410b-8368-57fb8c392e72';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set price = '$105' where id = '8505377b-4141-410b-8368-57fb8c392e72';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (price, description): The class's own page gives the price, and registration is open.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The class''s own page gives the price, and registration is open.', jsonb_build_object('price', price, 'description', description)
  from public.club_events where id = '8e291828-07c1-417f-8f28-f8df61c6ef21';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set price = '$40', description = 'An Avon Folk School course on pruning backyard apple trees, covering why and when to prune, methods, tools, and the do''s and don''ts, including for trees that haven''t been pruned in years. Each student can try some pruning. Bring your own loppers, pruners or tree saws if you have them; extra tools will be on hand.' where id = '8e291828-07c1-417f-8f28-f8df61c6ef21';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (price): The class's own page gives the price.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The class''s own page gives the price.', jsonb_build_object('price', price)
  from public.club_events where id = '030190a1-596d-4725-bbfb-1fa98f8ce9ce';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set price = '$165' where id = '030190a1-596d-4725-bbfb-1fa98f8ce9ce';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (title): The title now says what kind of meet it is.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The title now says what kind of meet it is.', jsonb_build_object('title', title)
  from public.club_events where id = '893d3781-0b31-41ef-9876-41a4d7ef57b0';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set title = 'South Speech Meet · MS' where id = '893d3781-0b31-41ef-9876-41a4d7ef57b0';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (title): The ages are on the Event's own line.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The ages are on the Event''s own line.', jsonb_build_object('title', title)
  from public.club_events where id = '89946524-1d9f-49c7-8048-e51931dec66d';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set title = 'Youth Flag Football' where id = '89946524-1d9f-49c7-8048-e51931dec66d';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (title): Sauk Rapids-Rice hosts it: four teams, and Alexandria is a guest.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Sauk Rapids-Rice hosts it: four teams, and Alexandria is a guest.', jsonb_build_object('title', title)
  from public.club_events where id = '786b7bd2-0836-4c41-b98b-d877d8dae155';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set title = 'Sauk Rapids-Rice Wrestling Quad' where id = '786b7bd2-0836-4c41-b98b-d877d8dae155';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (shows_from): A ticketed concert shows 4 weeks ahead (event-lead-time).
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: A ticketed concert shows 4 weeks ahead (event-lead-time).', jsonb_build_object('shows_from', shows_from)
  from public.club_events where id = '00e3cc59-566a-471a-b8fe-d306939aaccf';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set shows_from = '2026-12-18' where id = '00e3cc59-566a-471a-b8fe-d306939aaccf';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (shows_from): A ticketed concert shows 4 weeks ahead (event-lead-time).
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: A ticketed concert shows 4 weeks ahead (event-lead-time).', jsonb_build_object('shows_from', shows_from)
  from public.club_events where id = '16c02b30-cc4d-4a7c-ad1f-4e8b42805cb8';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set shows_from = '2026-12-19' where id = '16c02b30-cc4d-4a7c-ad1f-4e8b42805cb8';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (shows_from): A ticketed concert shows 4 weeks ahead (event-lead-time).
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: A ticketed concert shows 4 weeks ahead (event-lead-time).', jsonb_build_object('shows_from', shows_from)
  from public.club_events where id = 'cc62bb55-8d7d-443e-a818-fcf07553b8b0';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set shows_from = '2026-12-24' where id = 'cc62bb55-8d7d-443e-a818-fcf07553b8b0';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (shows_from): A ticketed concert shows 4 weeks ahead (event-lead-time).
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: A ticketed concert shows 4 weeks ahead (event-lead-time).', jsonb_build_object('shows_from', shows_from)
  from public.club_events where id = 'c10ed2c1-6c3b-4e88-b022-b36b7fe59049';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set shows_from = '2027-01-24' where id = 'c10ed2c1-6c3b-4e88-b022-b36b7fe59049';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (shows_from): A ticketed concert shows 4 weeks ahead (event-lead-time).
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: A ticketed concert shows 4 weeks ahead (event-lead-time).', jsonb_build_object('shows_from', shows_from)
  from public.club_events where id = '52ed6200-e0d6-4e0d-aa55-5c088ee3efb3';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set shows_from = '2027-01-29' where id = '52ed6200-e0d6-4e0d-aa55-5c088ee3efb3';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (shows_from): A ticketed concert shows 4 weeks ahead (event-lead-time).
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: A ticketed concert shows 4 weeks ahead (event-lead-time).', jsonb_build_object('shows_from', shows_from)
  from public.club_events where id = '91be5b69-9bad-4ebf-9c3c-20af5b0e2f82';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set shows_from = '2027-02-09' where id = '91be5b69-9bad-4ebf-9c3c-20af5b0e2f82';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (shows_from): A ticketed concert shows 4 weeks ahead (event-lead-time).
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: A ticketed concert shows 4 weeks ahead (event-lead-time).', jsonb_build_object('shows_from', shows_from)
  from public.club_events where id = 'be318b96-2085-4564-8c5c-a8f2ece2ced0';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set shows_from = '2027-02-13' where id = 'be318b96-2085-4564-8c5c-a8f2ece2ced0';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (shows_from): Every date of a series shows as early as the others, 4 weeks ahead (event-lead-time).
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Every date of a series shows as early as the others, 4 weeks ahead (event-lead-time).', jsonb_build_object('shows_from', shows_from)
  from public.club_events where id = '4413c7cb-1a49-413f-bd17-3b678d2b4281';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set shows_from = '2026-12-15' where id = '4413c7cb-1a49-413f-bd17-3b678d2b4281';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (shows_from): Every date of a series shows as early as the others, 4 weeks ahead (event-lead-time).
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Every date of a series shows as early as the others, 4 weeks ahead (event-lead-time).', jsonb_build_object('shows_from', shows_from)
  from public.club_events where id = '3983d440-3c7f-4731-808f-1cb44bf56734';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set shows_from = '2027-01-19' where id = '3983d440-3c7f-4731-808f-1cb44bf56734';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (shows_from, price, title): The second night reads and shows as its first night does, 8 weeks ahead.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The second night reads and shows as its first night does, 8 weeks ahead.', jsonb_build_object('shows_from', shows_from, 'price', price, 'title', title)
  from public.club_events where id = '2e617979-1a30-46fc-abdc-00e5ce1b062d';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set shows_from = '2026-12-19', price = 'Free; donations to Outdoor U welcome', title = 'Luminary Hikes at the Abbey Arboretum' where id = '2e617979-1a30-46fc-abdc-00e5ce1b062d';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- 2. Twelve hidden copies of Events that are live: none has shown, each has its live twin on the same day and time

-- Taken out (duplicate), kept 0193103e: A hidden copy of a live Event.
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 0193103e. By hand, duplicate: A hidden copy of a live Event.', jsonb_build_object('status', status)
from public.club_events where id = '98adc93f-681d-4886-8ecd-2bcf331edd86';
update public.club_events set status = 'rejected', review_reason = 'duplicate' where id = '98adc93f-681d-4886-8ecd-2bcf331edd86';

-- Taken out (duplicate), kept e09fb5ed: A hidden copy of a live Event.
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as e09fb5ed. By hand, duplicate: A hidden copy of a live Event.', jsonb_build_object('status', status)
from public.club_events where id = 'fe8d08d4-e14d-4ff4-84fd-930814f944cc';
update public.club_events set status = 'rejected', review_reason = 'duplicate' where id = 'fe8d08d4-e14d-4ff4-84fd-930814f944cc';

-- Taken out (duplicate), kept 8f5ef4b0: A hidden copy of a live Event.
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 8f5ef4b0. By hand, duplicate: A hidden copy of a live Event.', jsonb_build_object('status', status)
from public.club_events where id = '1d34578b-d2e5-4e6f-abdf-035da009455d';
update public.club_events set status = 'rejected', review_reason = 'duplicate' where id = '1d34578b-d2e5-4e6f-abdf-035da009455d';

-- Taken out (duplicate), kept 189cb90d: A hidden copy of a live Event.
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 189cb90d. By hand, duplicate: A hidden copy of a live Event.', jsonb_build_object('status', status)
from public.club_events where id = 'cc78cb18-bab0-4481-b9c9-97b235451e9c';
update public.club_events set status = 'rejected', review_reason = 'duplicate' where id = 'cc78cb18-bab0-4481-b9c9-97b235451e9c';

-- Taken out (duplicate), kept 5fde5311: A hidden copy of a live Event.
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 5fde5311. By hand, duplicate: A hidden copy of a live Event.', jsonb_build_object('status', status)
from public.club_events where id = '9a8e3de9-b357-46ea-944f-5bf3ddb98eef';
update public.club_events set status = 'rejected', review_reason = 'duplicate' where id = '9a8e3de9-b357-46ea-944f-5bf3ddb98eef';

-- Taken out (duplicate), kept dba9a74d: A hidden copy of a live Event.
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as dba9a74d. By hand, duplicate: A hidden copy of a live Event.', jsonb_build_object('status', status)
from public.club_events where id = 'b37f40aa-d2aa-4d4d-aa2b-9ccadec71173';
update public.club_events set status = 'rejected', review_reason = 'duplicate' where id = 'b37f40aa-d2aa-4d4d-aa2b-9ccadec71173';

-- Taken out (duplicate), kept 3a94c455: A hidden copy of a live Event.
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 3a94c455. By hand, duplicate: A hidden copy of a live Event.', jsonb_build_object('status', status)
from public.club_events where id = 'e1052c86-a11c-4e02-952a-3df732749a59';
update public.club_events set status = 'rejected', review_reason = 'duplicate' where id = 'e1052c86-a11c-4e02-952a-3df732749a59';

-- Taken out (duplicate), kept 2185f06a: A hidden copy of a live Event.
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 2185f06a. By hand, duplicate: A hidden copy of a live Event.', jsonb_build_object('status', status)
from public.club_events where id = '9c5a0d7b-77b0-434d-88dd-1e2a80df780e';
update public.club_events set status = 'rejected', review_reason = 'duplicate' where id = '9c5a0d7b-77b0-434d-88dd-1e2a80df780e';

-- Taken out (duplicate), kept 71669ad8: A hidden copy of a live Event.
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 71669ad8. By hand, duplicate: A hidden copy of a live Event.', jsonb_build_object('status', status)
from public.club_events where id = '60d9f297-bc87-4fe6-930d-db61d9b585f0';
update public.club_events set status = 'rejected', review_reason = 'duplicate' where id = '60d9f297-bc87-4fe6-930d-db61d9b585f0';

-- Taken out (duplicate), kept 47fe470d: A hidden copy of a live Event.
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 47fe470d. By hand, duplicate: A hidden copy of a live Event.', jsonb_build_object('status', status)
from public.club_events where id = '82fb27bf-b021-433c-8f51-6f253decc92f';
update public.club_events set status = 'rejected', review_reason = 'duplicate' where id = '82fb27bf-b021-433c-8f51-6f253decc92f';

-- Taken out (duplicate), kept e49e032e: A hidden copy of a live Event.
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as e49e032e. By hand, duplicate: A hidden copy of a live Event.', jsonb_build_object('status', status)
from public.club_events where id = '0b7ad6e7-f8cc-46ab-8695-dbda7f7fbf6a';
update public.club_events set status = 'rejected', review_reason = 'duplicate' where id = '0b7ad6e7-f8cc-46ab-8695-dbda7f7fbf6a';

-- Taken out (duplicate), kept 1acb4bd4: A hidden copy of a live Event.
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 1acb4bd4. By hand, duplicate: A hidden copy of a live Event.', jsonb_build_object('status', status)
from public.club_events where id = '86b8efd4-a7c0-4ffe-8f61-4103bb01c678';
update public.club_events set status = 'rejected', review_reason = 'duplicate' where id = '86b8efd4-a7c0-4ffe-8f61-4103bb01c678';

-- 3. Two visiting teams were in the app twice; the one with the logo stays and learns the other name
update public.teams set aliases = array['MSC Fusion'] where id = 'fusion' and aliases = '{}';
update public.teams set aliases = array['MSOE'] where id = 'milwaukee-school-of-engineering' and aliases = '{}';
update public.club_events set team_ids = array['sartell', 'fusion']
where id = (select id from public.club_events where team_ids = array['sartell', 'msc-fusion'] and event_date = '2027-01-12');
update public.club_events set team_ids = array['saint-benedict', 'milwaukee-school-of-engineering']
where id = (select id from public.club_events where team_ids = array['saint-benedict', 'msoe'] and event_date = '2027-03-27');
delete from public.teams t where t.id in ('msc-fusion', 'msoe')
  and not exists (select 1 from public.club_events e where t.id = any(e.team_ids) or t.id = any(e.meet_teams))
  and not exists (select 1 from public.town_follows f where f.target_type = 'team' and f.target_id = t.uuid);

-- 4. Places
-- Anfinson Thompson & Company is Haga Kommer now: its own address forwards there, and Haga Kommer's St. Joseph page has
-- the same suite and phone. Its Facebook link stays as it was.
update public.places set name = 'Haga Kommer',
  about = 'Haga Kommer is an accounting and advisory firm with an office on County Road 75 East, known before as Anfinson Thompson & Company. It helps people and businesses with taxes, accounting, payroll and audits. The firm also offers wealth management, legal, insurance and banking services.',
  links = '[{"kind": "website", "url": "https://www.hagakommer.com/st-joseph-office"}, {"kind": "facebook", "url": "https://www.facebook.com/anfinsonthompson"}]'::jsonb
where entry_id = 'anfinson-thompson-pa';

-- Prairiescapes was in the app twice. The page with the photos and hours stays and takes the fuller About.
update public.places k set about = d.about, name = 'Prairiescapes'
from public.places d where k.entry_id = 'prairiescapes' and d.entry_id = 'steves-landscape-service' and d.closed_at is null;
update public.places set closed_at = now() where entry_id = 'steves-landscape-service' and closed_at is null;

-- Hours from each Place's own site (their registry entries say hours_from: website).
update public.places set hours = hours || '{"mon": [["08:00", "20:00"]], "tue": [["08:00", "17:00"]], "wed": [["08:00", "16:00"]], "thu": [["08:00", "15:00"]], "fri": [], "sat": [], "sun": []}'::jsonb
where entry_id = 'angela-larcom-counseling';
update public.places set hours = hours || '{"mon": [["09:00", "19:00"]], "tue": [["09:00", "19:00"]], "wed": [["09:00", "19:00"]], "thu": [["09:00", "14:00"]], "fri": [], "sat": [], "sun": []}'::jsonb
where entry_id = 'cedar-street-salon-spa';
update public.places set hours = hours || '{"mon": [["07:30", "11:00"], ["14:30", "17:30"]], "tue": [["07:30", "11:00"], ["14:30", "17:30"]], "wed": [["07:30", "11:00"], ["14:30", "17:30"]], "thu": [["07:30", "11:00"], ["14:30", "17:30"]], "fri": [["07:30", "11:00"], ["14:30", "17:30"]]}'::jsonb
where entry_id = 'darling-dog-care';
update public.places set hours = hours || '{"mon": [["08:30", "16:30"]], "tue": [["08:30", "16:30"]], "wed": [["08:30", "16:30"]], "thu": [["08:30", "16:30"]], "fri": [["08:30", "16:30"]], "sat": [], "sun": []}'::jsonb
where entry_id = 'central-mn-realty';
update public.places set hours = hours || '{"mon": [["08:30", "17:00"]], "tue": [["08:30", "17:00"]], "wed": [["08:30", "17:00"]], "thu": [["08:30", "17:00"]], "fri": [["08:30", "17:00"]], "sat": [], "sun": []}'::jsonb
where entry_id = 'rivers-bend-cottage-homes';
