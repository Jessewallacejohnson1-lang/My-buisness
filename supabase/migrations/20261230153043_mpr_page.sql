-- A Place page for Minnesota Public Radio (BP app area-news 13; Jesse, 2026-12-29: "yes add to buildlist and merge", to
-- "should Stearns County and Minnesota Public Radio get pages?", and 2026-12-30: "yes to all", to its map point). Its
-- News carry `minnesota-public-radio` in place_entry_id, and a card's logo and name open a Place only, so with no row
-- here its cards showed "M" and its name opened nothing. Built as 20261230002826_county_page.sql, its other half: the
-- registry entry's name, its St. John's studio's address and spot (the Census geocoder's point for the address, 40 m
-- from Wimmer Hall; Google's listing for KNSR, same phone and site, is 34 m off), the About and links two separate
-- readers both found on MPR's own sites (mpr.org, mprnews.org), and the Search word that Google listing shows
-- ("Radio broadcaster"). The logo follows by logo-3d (wall: false). Data only.
insert into public.places (entry_id, name, address, lat, lon, family, primary_type, types, source, about, links, category)
select * from (values
  ('minnesota-public-radio', 'Minnesota Public Radio', '31802 County Road 159, Collegeville, MN 56321', 45.579313, -94.394573, 'business',
   'radio', array['radio', 'business']::text[], 'registry',
   'Minnesota Public Radio is a nonprofit radio network with three services: MPR News, YourClassical MPR and The Current. It began broadcasting from Saint John''s University in Collegeville on January 22, 1967, and MPR News still has a reporting bureau in Collegeville. Around St. Cloud, MPR News is on KNSR 88.9 FM and YourClassical MPR is on KSJR 90.1 FM.',
   '[{"kind": "website", "url": "https://www.mpr.org/"}, {"kind": "facebook", "url": "https://www.facebook.com/MinnesotaPublicRadio"}, {"kind": "instagram", "url": "https://www.instagram.com/minnesotapublicradio/"}]'::jsonb,
   'Radio broadcaster')
) as v(entry_id, name, address, lat, lon, family, primary_type, types, source, about, links, category)
where not exists (select 1 from public.places p where p.entry_id = v.entry_id);

-- What the owner match reads (place_facts): the registry's town and listed phone.
insert into public.place_facts (entry_id, town, phone, other_names) values
  ('minnesota-public-radio', 'st-joseph-mn', '+13203637702', '{}'::text[])
on conflict (entry_id) do update set town = excluded.town, phone = excluded.phone, other_names = excluded.other_names;
