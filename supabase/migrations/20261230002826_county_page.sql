-- A Place page for Stearns County (BP app area-news 13; Jesse, 2026-12-29: "yes add to buildlist and merge", to
-- "should Stearns County and Minnesota Public Radio get pages?"). Its 22 News carry `stearns-county` in
-- place_entry_id, and a card's logo and name open a Place only, so with no row here its cards showed "S" and its
-- name opened nothing. Built as area-news 06's outlet pages (20261225152255_outlet_pages.sql): the registry entry's
-- name, its main office's address and spot (Overture's point for "Stearns County MN Government"; the Census
-- geocoder's for the same address is 35 m off), the About and links two separate readers both found on
-- stearnscountymn.gov, and the Search word Google Maps gives the Administration Center ("County government office").
-- Minnesota Public Radio waits: no Overture point for its St. John's studio (Wimmer Hall), so its spot has one check.
-- The logo follows by logo-3d (wall: false). Data only.
insert into public.places (entry_id, name, address, lat, lon, family, primary_type, types, source, about, links, category)
select * from (values
  ('stearns-county', 'Stearns County', '705 Courthouse Square, St. Cloud, MN 56303', 45.561176, -94.162171, 'business',
   'gov', array['gov', 'government']::text[], 'registry',
   'Stearns County is the county government for Stearns County in central Minnesota, home to 30 cities and 34 townships. St. Cloud is its county seat. A board of five commissioners, one from each district, leads it, and a County Administrator runs county services as the board directs.',
   '[{"kind": "website", "url": "https://www.stearnscountymn.gov/"}, {"kind": "facebook", "url": "https://www.facebook.com/StearnsCounty/"}, {"kind": "instagram", "url": "https://www.instagram.com/stearnscounty/"}]'::jsonb,
   'County government office')
) as v(entry_id, name, address, lat, lon, family, primary_type, types, source, about, links, category)
where not exists (select 1 from public.places p where p.entry_id = v.entry_id);

-- What the owner match reads (place_facts): the registry's town and listed phone.
insert into public.place_facts (entry_id, town, phone, other_names) values
  ('stearns-county', 'st-joseph-mn', '+13206563600', '{}'::text[])
on conflict (entry_id) do update set town = excluded.town, phone = excluded.phone, other_names = excluded.other_names;
