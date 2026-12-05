-- Data audit, Places round three (BP app data-audit 03; Jesse 2026-12-04: "yes to all", "Yes, agents", "Add both").
-- Each change below went live because two separate agent checks agreed on it (Jesse: no hand check). None of the
-- hidden places has an upcoming Event. Way back: empty closed_at for a hide (and apple_place_id, else the morning's
-- Apple check may hide it again); the old names and addresses are in the comments.
begin;

-- Gone from town (place-pages 06's CHECK list). Their registry entries are retired in the same commit.
update public.places set closed_at = now() where closed_at is null and entry_id in (
  'fine-line-entertainment',              -- moved to 250 Central Ave S, Watkins (its own site)
  'collegeville-brokerage',               -- moved to 31426 Hundred Acre Rd, Avon (its own site)
  'fieldstone-farm',                      -- house listings: "formerly Fieldstone Farm", now a home
  'kostreba-appliance-services-center',   -- its site sends to Omega Force Appliance Repair, St. Cloud
  'st-joseph-plumbing-heating-irrigation',-- owner since 1967 died 2015, no trace since
  'victory-nutrition',                    -- Suite B is leased to Wandering Cow Ice Cream Shop (Dec 3, 2026)
  'amcon-block-precast'                   -- TCC Materials' St. Joseph yard: one business, tcc-materials stays
);

-- Names the places use now (old name in the comment; kept as the registry entry's aka).
update public.places set name = 'YOUnique Wellness' where entry_id = 'justina-massage' and name = 'Justina Massage';
update public.places set name = 'Prairiescapes' where entry_id = 'steves-landscape-service' and name = 'Steve''s Landscape Service';
update public.places set name = 'Art and Heritage Place' where entry_id = 'st-benedicts-art-heritage' and name = 'St Benedicts Art & Heritage';
update public.places set name = 'St. Joseph Off-Sale Liquor' where entry_id = 'joseph-liquor-off-sale-st'
  and name = 'Saint Joseph Off Sale Liquor (Hollander''s St. Joseph Liquor Shoppe)';

-- Addresses. Curtis Marketing Group was at 38 E Birch Street (45.567275, -94.316949); the pin is the Census point.
update public.places set address = '9402 November Dr, St. Joseph, MN 56374', lat = 45.58949, lon = -94.30576
where entry_id = 'curtis-marketing-group' and address = '38 E Birch Street, St. Joseph, MN 56374';
-- The dog park is in Millstream Park (was 31015 County Rd 3); its pin stays.
update public.places set address = '725 County Rd 75 W, St. Joseph, MN 56374'
where entry_id = 'city-of-st-joseph-dog-park' and address = '31015 County Rd 3, St. Joseph, MN 56374';

-- PL-07: Blooming Buds Dispensary, open since Sept. 26, 2026; 21 and over only. Thai Bodywork is not added: both
-- checks found it no longer takes bookings in St. Joseph.
insert into public.places (entry_id, name, address, lat, lon, family, primary_type, types, source, about, links, hours,
                           adults_only, category, apple_place_id)
select 'blooming-buds-dispensary', 'Blooming Buds Dispensary', '710 County Road 75 E, Unit 106, St. Joseph, MN 56374',
  45.567085, -94.308017, 'business', 'cannabis_store', array['cannabis_store', 'business'], 'registry',
  'Blooming Buds is a locally owned cannabis dispensary in St. Joseph, Minnesota, serving St. Joseph, St. Cloud and Central Minnesota. Shop cannabis, edibles, flower, pre-rolls, vapes and more.',
  '[{"kind": "website", "url": "https://www.bloomingbudsdispensary.com/"}]'::jsonb,
  '{"mon": [["10:00", "20:00"]], "tue": [["10:00", "20:00"]], "wed": [["10:00", "20:00"]], "thu": [["10:00", "20:00"]],
    "fri": [["10:00", "20:00"]], "sat": [["10:00", "20:00"]], "sun": [["10:00", "20:00"]]}'::jsonb,
  true, 'Cannabis store', 'I60C51BD36EB1FF6'
where not exists (select 1 from public.places where entry_id = 'blooming-buds-dispensary');

commit;
