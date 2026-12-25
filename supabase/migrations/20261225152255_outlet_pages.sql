-- A Place page for the eight outside news outlets (BP app area-news 06; Jesse, 2026-12-25: "for the profile pic, make an
-- account for that news station", and "yes toall 8" to Place pages for all eight).
--
-- An outlet's News carries its registry id in place_entry_id, and a card's logo and name open a Place only, so an
-- outlet with no row in public.places showed its first letter and its name opened nothing. Each row is the registry
-- entry as sources/scripts/place_rows.py writes it (name, its office's address and spot, types), with the About,
-- links and Search word two separate readers agreed on: both read the outlet's own site, and the About holds only
-- what both found there. The Search word is Google Maps' own (KNSI, KVSC and WJON's listing say "Radio broadcaster",
-- the two city halls "City Hall"); Google lists no office for St. Cloud LIVE, The Record or the Cold Spring Record, so
-- theirs is left empty and the app shows the type's own word ("Newspaper"). St. Cloud LIVE has no phone: its site
-- lists only its owner's toll-free customer line. Logos follow by logo-3d. Data only.
insert into public.places (entry_id, name, address, lat, lon, family, primary_type, types, source, about, links, category)
select * from (values
  ('wjon', 'WJON', '640 Lincoln Ave SE, St. Cloud, MN 56304', 45.559781, -94.140628, 'business', 'radio', array['radio', 'business']::text[], 'registry',
   'WJON is a news radio station in St. Cloud, heard on AM 1240 and 95.3 FM. It is a Townsquare Media station. Its news staff reports on St. Cloud and Central Minnesota on the air and on its website, and it carries ABC News.',
   '[{"kind": "website", "url": "https://wjon.com/"}, {"kind": "facebook", "url": "https://www.facebook.com/1240WJON"}]'::jsonb, 'Radio broadcaster'),
  ('knsi', 'KNSI', '619 W St. Germain St, St. Cloud, MN 56301', 45.560544, -94.160279, 'business', 'radio', array['radio', 'business']::text[], 'registry',
   'KNSI is a St. Cloud radio station heard on AM 1450 and FM 99.3. It is part of Leighton Media. It reports local news, weather, sports and community information for the St. Cloud area.',
   '[{"kind": "website", "url": "https://knsiradio.com/"}, {"kind": "facebook", "url": "https://www.facebook.com/knsiradio"}]'::jsonb, 'Radio broadcaster'),
  ('st-cloud-live', 'St. Cloud LIVE', '113 5th Ave S, St. Cloud, MN 56301', 45.559646, -94.157202, 'business', 'newspaper', array['newspaper', 'business']::text[], 'registry',
   'St. Cloud LIVE is a local news outlet for St. Cloud. It is part of Forum Communications, a family-owned media company based in Fargo. It covers local news and sports on its website and in a weekly print paper.',
   '[{"kind": "website", "url": "https://www.stcloudlive.com/"}, {"kind": "facebook", "url": "https://www.facebook.com/stcloudlive"}, {"kind": "instagram", "url": "https://www.instagram.com/stcloudlive/"}]'::jsonb, null),
  ('the-record-csbsju', 'The Record', 'Mary Hall 025, Collegeville, MN 56321', 45.581203, -94.39437, 'business', 'newspaper', array['newspaper', 'business']::text[], 'registry',
   'The Record is the independent student newspaper of the College of Saint Benedict and Saint John''s University, published since 1888. Students founded it and run it, and student editors make its editorial decisions. It comes out weekly in the school year and covers news, variety, opinion and sports.',
   '[{"kind": "website", "url": "https://www.csbsjurecord.com/"}, {"kind": "facebook", "url": "https://www.facebook.com/TheRecordCSBSJU"}, {"kind": "instagram", "url": "https://www.instagram.com/csbsjurecord/"}]'::jsonb, null),
  ('city-of-st-cloud', 'City of St. Cloud', '1201 7th St S, St. Cloud, MN 56301', 45.55424, -94.16557, 'business', 'gov', array['gov', 'government']::text[], 'registry',
   'The City of St. Cloud is the city government of St. Cloud, led by a mayor and a City Council. The city was formed in 1856, when three early settlements were united.',
   '[{"kind": "website", "url": "https://www.ci.stcloud.mn.us/"}, {"kind": "facebook", "url": "https://www.facebook.com/cityofstcloudMN/"}]'::jsonb, 'City Hall'),
  ('kvsc', 'KVSC', '27 Stewart Hall, St. Cloud, MN 56301', 45.552919, -94.147822, 'business', 'radio', array['radio', 'business']::text[], 'registry',
   'KVSC 88.1 FM is a non-commercial college radio station licensed to St. Cloud State University, on the air since May 10, 1967. Student employees and community volunteers run it. It plays eclectic music and public affairs programs at 16,500 watts, and it holds a 50-hour Trivia Weekend each year.',
   '[{"kind": "website", "url": "https://www.kvsc.org/"}, {"kind": "facebook", "url": "https://www.facebook.com/kvsc881fm/"}, {"kind": "instagram", "url": "https://www.instagram.com/kvsc881fm/"}]'::jsonb, 'Radio broadcaster'),
  ('city-of-waite-park', 'City of Waite Park', '19 13th Ave N, Waite Park, MN 56387', 45.554074, -94.233857, 'business', 'gov', array['gov', 'government']::text[], 'registry',
   'The City of Waite Park is the city government of Waite Park. The city incorporated as a village in 1893 and is named for Henry Chester Waite of St. Cloud. A mayor and four council members, all elected at large, lead it, and the council appoints a city administrator.',
   '[{"kind": "website", "url": "https://www.ci.waitepark.mn.us/"}, {"kind": "facebook", "url": "https://www.facebook.com/CityofWaiteParkMinnesota"}]'::jsonb, 'City Hall'),
  ('cold-spring-record', 'Cold Spring Record', '403 West Wind Ct, Cold Spring, MN 56320', 45.449757, -94.437492, 'business', 'newspaper', array['newspaper', 'business']::text[], 'registry',
   'The Cold Spring Record is a newspaper in Cold Spring, Minnesota. It carries local stories, obituaries and a community calendar, in print and online, with an archive of past issues. The business also runs a custom printing service.',
   '[{"kind": "website", "url": "https://csrecord.net/"}, {"kind": "facebook", "url": "https://www.facebook.com/coldspringrecord"}]'::jsonb, null)
) as v(entry_id, name, address, lat, lon, family, primary_type, types, source, about, links, category)
where not exists (select 1 from public.places p where p.entry_id = v.entry_id);

-- What the owner match reads (place_facts): the registry's town, listed phone and other names.
insert into public.place_facts (entry_id, town, phone, other_names) values
  ('wjon', 'st-joseph-mn', '+13202514422', array['WJON News', 'AM 1240 WJON']::text[]),
  ('knsi', 'st-joseph-mn', '+13202511990', array['KNSI Radio', 'KNSI News', 'AM 1450 KNSI']::text[]),
  ('st-cloud-live', 'st-joseph-mn', null, array['St. Cloud Live', 'stcloudlive.com']::text[]),
  ('the-record-csbsju', 'st-joseph-mn', '+13203632540', array['The Record (CSB/SJU)', 'CSB/SJU Record']::text[]),
  ('city-of-st-cloud', 'st-joseph-mn', '+13202557200', '{}'::text[]),
  ('kvsc', 'st-joseph-mn', '+13203083053', array['KVSC 88.1', 'KVSC News']::text[]),
  ('city-of-waite-park', 'st-joseph-mn', '+13202526822', '{}'::text[]),
  ('cold-spring-record', 'st-joseph-mn', '+13206858621', '{}'::text[])
on conflict (entry_id) do update set town = excluded.town, phone = excluded.phone, other_names = excluded.other_names;
