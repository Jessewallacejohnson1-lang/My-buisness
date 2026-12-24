-- A Place page for the six bodies whose social accounts now wear their own names (BP app news 05; Jesse, 2026-12-23:
-- "Yes make sure there's a page fix", and "Yes" to Place pages like District 742's).
--
-- A post's logo and name open a Place only, so a body with no row in public.places showed no logo and its name
-- opened nothing. Each row is the registry entry as sources/scripts/place_rows.py writes it (name, its office's
-- address and spot, types), with the About, links and Search word two separate checks agreed on: both read the
-- body's own site, and the About holds only what both found. Where Google's word did not say what the body is
-- (Sartell's "School center", the Catholic system's "School district office") or Google lists no office (ROCORI),
-- the Search word is left empty and the app shows the type's own word. Catholic Community Schools' Instagram is
-- left out: its own site links it, and the profile did not answer. Logos follow by logo-3d. Data only.
insert into public.places (entry_id, name, address, lat, lon, family, primary_type, types, source, about, links, category)
select * from (values
  ('sartell-st-stephen-schools', 'Sartell-St. Stephen Schools', '212 3rd Ave N, Sartell, MN 56377', 45.622515, -94.207933, 'business', 'school_district', array['school_district', 'school']::text[], 'registry',
   'Sartell-St. Stephen Schools (ISD 748) is the public school district for Sartell and St. Stephen. It teaches preschool through 12th grade at five schools: Oak Ridge Early Learning Center, Pine Meadow Primary School, Riverview Intermediate School, Sartell Middle School and Sartell High School.',
   '[{"kind": "website", "url": "https://www.isd748.org/"}, {"kind": "facebook", "url": "https://www.facebook.com/ISD748"}, {"kind": "instagram", "url": "https://www.instagram.com/isd748"}]'::jsonb, null),
  ('rocori-school-district', 'ROCORI School District', '534 5th Ave N, Cold Spring, MN 56320', 45.464079, -94.428239, 'business', 'school_district', array['school_district', 'school']::text[], 'registry',
   'ROCORI School District is the public school district for Rockville, Cold Spring and Richmond, southwest of St. Cloud along Highway 23. It has an elementary school in each town: John Clark Elementary in Rockville, Cold Spring Elementary and Richmond Elementary. ROCORI Middle School, ROCORI High School and an Alternative Learning Center are in Cold Spring.',
   '[{"kind": "website", "url": "https://www.rocori.k12.mn.us/"}, {"kind": "facebook", "url": "https://www.facebook.com/rocoridistrict"}, {"kind": "instagram", "url": "https://www.instagram.com/rocoridistrict"}]'::jsonb, null),
  ('sauk-rapids-rice-schools', 'Sauk Rapids-Rice Schools', '1833 Osauka Rd NE, Sauk Rapids, MN 56379', 45.609714, -94.125878, 'business', 'school_district', array['school_district', 'school']::text[], 'registry',
   'Sauk Rapids-Rice Schools is the public school district for all or parts of Sauk Rapids and Rice, with over 4,500 students. It has three elementary schools (Mississippi Heights, Pleasantview and Rice), Sauk Rapids-Rice Middle School and Sauk Rapids-Rice High School, and it runs early childhood programs. The district took its name in 1969, when Rice voted to join the Sauk Rapids school district.',
   '[{"kind": "website", "url": "https://www.isd47.org/"}, {"kind": "facebook", "url": "https://www.facebook.com/SaukRapidsRiceSchools"}, {"kind": "instagram", "url": "https://www.instagram.com/srrschoolsisd47"}]'::jsonb, 'School district office'),
  ('catholic-community-schools', 'Catholic Community Schools', '207 7th Ave N, St. Cloud, MN 56303', 45.562112, -94.162561, 'business', 'place_of_learning', array['place_of_learning', 'school']::text[], 'registry',
   'Catholic Community Schools is a Catholic school system in the St. Cloud area for preschool through 12th grade. It has five elementary schools: All Saints Academy, St. Elizabeth Ann Seton, St. Katharine Drexel, St. Francis Xavier in Sartell and St. Joseph Catholic School in St. Joseph. Older students go to Cathedral Middle School and Cathedral High School.',
   '[{"kind": "website", "url": "https://ccsprek12.org/"}, {"kind": "facebook", "url": "https://www.facebook.com/ccsstcloud"}]'::jsonb, null),
  ('boys-girls-clubs-of-central-minnesota', 'Boys & Girls Clubs of Central Minnesota', '345 30th Ave N, St. Cloud, MN 56303', 45.560074, -94.195063, 'business', 'nonprofits_charities', array['nonprofits_charities', 'community_group']::text[], 'registry',
   'Boys & Girls Clubs of Central Minnesota has run youth programs since 1974. Its Clubs in St. Cloud, Waite Park and Little Falls are open after school and in summer for youth in kindergarten through 12th grade. It also runs KIDSTOP, school-age child care at elementary schools in the St. Cloud, Sartell-St. Stephen, Sauk Rapids-Rice and Little Falls districts, including Kennedy in St. Joseph.',
   '[{"kind": "website", "url": "https://www.bgcmn.org/"}, {"kind": "facebook", "url": "https://www.facebook.com/BGCMN"}, {"kind": "instagram", "url": "https://www.instagram.com/bgcmn"}]'::jsonb, 'Youth organization'),
  ('country-manor-campus', 'Country Manor Campus', '520 1st St NE, Sartell, MN 56377', 45.617064, -94.190041, 'business', 'healthcare_medical', array['healthcare_medical', 'business']::text[], 'registry',
   'Country Manor Campus in Sartell opened more than 50 years ago as a 64-bed nursing home. It now offers senior housing, assisted living, memory care, long-term care, short-term rehabilitation and home health care. The campus also has child care, a restaurant, a store, a pharmacy, a clinic and a chapel. Country Manor has a second campus, Woodcrest, in St. Joseph.',
   '[{"kind": "website", "url": "https://www.countrymanorcampus.org/"}, {"kind": "facebook", "url": "https://www.facebook.com/countrymanorcampus"}, {"kind": "instagram", "url": "https://www.instagram.com/countrymanorcampus"}]'::jsonb, 'Assisted living facility')
) as v(entry_id, name, address, lat, lon, family, primary_type, types, source, about, links, category)
where not exists (select 1 from public.places p where p.entry_id = v.entry_id);

-- What the owner match reads (place_facts): the registry's town and listed phone.
insert into public.place_facts (entry_id, town, phone, other_names) values
  ('sartell-st-stephen-schools', 'st-joseph-mn', '+13206563701', '{}'::text[]),
  ('rocori-school-district', 'st-joseph-mn', '+13206854901', '{}'::text[]),
  ('sauk-rapids-rice-schools', 'st-joseph-mn', '+13202534703', '{}'::text[]),
  ('catholic-community-schools', 'st-joseph-mn', '+13202587653', '{}'::text[]),
  ('boys-girls-clubs-of-central-minnesota', 'st-joseph-mn', '+13202527616', '{}'::text[]),
  ('country-manor-campus', 'st-joseph-mn', '+13202531920', '{}'::text[])
on conflict (entry_id) do update set town = excluded.town, phone = excluded.phone, other_names = excluded.other_names;
