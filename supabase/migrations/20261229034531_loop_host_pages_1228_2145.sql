-- A page for each host with coming Events and none (2026-12-28; BP app watch-every-place 73; Jesse, 2026-12-28:
-- "yes do all four strictly"). Two blind agents agreed on each part below; a part that split stays empty.
-- Written by BP app town-data-loop host_page.py. Logos and photos follow. Data only.

insert into public.places (entry_id, name, address, lat, lon, family, primary_type, types, source, about, links)
select 'dented-k-quarter-horse-ranch', 'Dented K Quarter Horse Ranch', '33202 County Road 3, Avon, MN 56310', 45.603825, -94.332542, 'business', 'horse_ranch', array['horse_ranch', 'business']::text[], 'registry', 'Dented K Quarter Horse Ranch breeds and trains quarter horses on County Road 3, north of St. Joseph. Rick Kaeter and his family own and run it. They have bred foundation quarter horses since 1995 and have focused on the Driftwood line since 2004, along with Blue Valentine bloodlines. The ranch also gives riding lessons, offers open riding by appointment and holds barrel and pole jackpots.', '[{"kind": "facebook", "url": "https://www.facebook.com/dentedkranch"}]'::jsonb
where not exists (select 1 from public.places where entry_id = 'dented-k-quarter-horse-ranch');

insert into public.place_facts (entry_id, town, phone, other_names) values ('dented-k-quarter-horse-ranch', 'st-joseph-mn', null, array['Dented K Ranch', 'Dented K']::text[])
on conflict (entry_id) do nothing;

update public.club_events set place_entry_id = 'dented-k-quarter-horse-ranch', lat = 45.603825, lng = -94.332542
 where source_name = 'Dented K Quarter Horse Ranch' and place_entry_id is null and lower(btrim(location)) = any (array['dented k quarter horse ranch', 'dented k ranch', 'dented k']::text[]);

insert into public.host_entries (name, entry_id) values ('Dented K Quarter Horse Ranch', 'dented-k-quarter-horse-ranch') on conflict (name) do nothing;

insert into public.town_pages (town, slug, name, kind, source_name, organizer, entry_id, links, about) values
  ('st-joseph-mn', 'red-dirt-road', 'Red Dirt Road', 'Band', 'Red Dirt Road', true, 'red-dirt-road', '[{"kind": "website", "url": "https://www.reddirtroadband.com/"}, {"kind": "facebook", "url": "https://www.facebook.com/RedDirtRoadBandMN"}, {"kind": "instagram", "url": "https://www.instagram.com/reddirtroadband/"}]'::jsonb, 'Red Dirt Road is a country band from Mankato that plays festivals, county fairs, weddings, corporate events and night clubs around the Midwest. The band is Joey Taylor on lead vocals, Brian Rush on guitar, Lukas Weide on bass and Brent Schubbe on drums. Its shows feature vocal harmonies and a large sound and light show.')
on conflict (town, slug) do nothing;

insert into public.host_entries (name, entry_id) values ('Red Dirt Road', 'red-dirt-road') on conflict (name) do nothing;

insert into public.town_pages (town, slug, name, kind, source_name, organizer, entry_id, links, about) values
  ('st-joseph-mn', 'frank-jaymes-and-the-saints', 'Frank Jaymes & The Saints', 'Band', 'Frank Jaymes & The Saints', true, 'frank-jaymes-and-the-saints', '[{"kind": "facebook", "url": "https://www.facebook.com/people/Frank-Jaymes-The-Saints/61594979337984/"}]'::jsonb, 'Frank Jaymes & The Saints is a country band from St. Joseph. It plays sing-along country music and more.')
on conflict (town, slug) do nothing;

insert into public.host_entries (name, entry_id) values ('Frank Jaymes & The Saints', 'frank-jaymes-and-the-saints') on conflict (name) do nothing;

insert into public.town_pages (town, slug, name, kind, source_name, organizer, entry_id, links, about) values
  ('st-joseph-mn', 'the-blt-band', 'The BLT Band', 'Band', 'The BLT Band', true, 'the-blt-band', '[{"kind": "facebook", "url": "https://www.facebook.com/bltbandmn"}]'::jsonb, 'The BLT Band plays a variety of rock and country music and travels throughout the upper Midwest. The band is a tribute to Bill Lommel.')
on conflict (town, slug) do nothing;

insert into public.host_entries (name, entry_id) values ('The BLT Band', 'the-blt-band') on conflict (name) do nothing;

insert into public.town_pages (town, slug, name, kind, source_name, organizer, entry_id, links, about) values
  ('st-joseph-mn', 'yellow-brick-knits', 'Yellow Brick Knits', 'Knitting classes', 'Yellow Brick Knits', true, 'yellow-brick-knits', '[{"kind": "facebook", "url": "https://www.facebook.com/people/Yellow-Brick-Knits/61580946884776/"}]'::jsonb, 'Yellow Brick Knits is Trudy Powell, a knitting instructor in the St. Cloud area. She teaches one-on-one lessons and leads groups. She also brings local knitters and crocheters together in public to work on their projects, as at her Stitch and Sip evenings at Milk & Honey Ciders.')
on conflict (town, slug) do nothing;

insert into public.host_entries (name, entry_id) values ('Yellow Brick Knits', 'yellow-brick-knits') on conflict (name) do nothing;

-- How the two agents answered.
insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split) values
  ('host_page', 'dented-k-quarter-horse-ranch|is_the_host', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'dented-k-quarter-horse-ranch|page_kind', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'dented-k-quarter-horse-ranch|spot', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'dented-k-quarter-horse-ranch|about', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'dented-k-quarter-horse-ranch|links', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'dented-k-quarter-horse-ranch|logo', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'dented-k-quarter-horse-ranch|photo', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'red-dirt-road|is_the_host', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'red-dirt-road|page_kind', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'red-dirt-road|spot', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'red-dirt-road|about', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'red-dirt-road|links', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'red-dirt-road|logo', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'red-dirt-road|photo', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'frank-jaymes-and-the-saints|is_the_host', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'frank-jaymes-and-the-saints|page_kind', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'frank-jaymes-and-the-saints|spot', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'frank-jaymes-and-the-saints|about', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'frank-jaymes-and-the-saints|links', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'frank-jaymes-and-the-saints|logo', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'frank-jaymes-and-the-saints|photo', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'the-blt-band|is_the_host', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'the-blt-band|page_kind', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'the-blt-band|spot', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'the-blt-band|about', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'the-blt-band|links', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'the-blt-band|logo', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'the-blt-band|photo', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'yellow-brick-knits|is_the_host', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'yellow-brick-knits|page_kind', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'yellow-brick-knits|spot', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'yellow-brick-knits|about', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'yellow-brick-knits|links', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'yellow-brick-knits|logo', 'both', '[true, false]'::jsonb, 0, 'false', true),
  ('host_page', 'yellow-brick-knits|photo', 'both', '[true, true]'::jsonb, 0, 'true', false);

-- The ranch's own Apple Maps place (apple_maps.py match: the same name, 1 m from its spot) and Google Maps' word for it.
update public.places set apple_place_id = 'ID8C39C0E973BA0B7', category = 'Ranch' where entry_id = 'dented-k-quarter-horse-ranch';
