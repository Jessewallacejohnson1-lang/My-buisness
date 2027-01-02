-- A page for each host with coming Events and none (2027-01-01; BP app watch-every-place 73; Jesse, 2026-12-28:
-- "yes do all four strictly"). Two blind agents agreed on each part below; a part that split stays empty.
-- Written by BP app town-data-loop host_page.py. Logos and photos follow. Data only.

insert into public.places (entry_id, name, address, lat, lon, family, primary_type, types, source, about, links)
select 'area-chamber-cloud-commerce-of-st', 'St. Cloud Area Chamber of Commerce', '1411 W St. Germain St, St. Cloud, MN 56301', 45.55668, -94.1691, 'business', 'business_services', array['business_services', 'community_group']::text[], 'registry', 'The St. Cloud Area Chamber of Commerce speaks up for businesses in Central Minnesota and helps them learn and meet each other. It serves Greater St. Cloud, including Sauk Rapids and Waite Park. Its programs include leadership and supervisor training, a young professionals group, networking events and scholarships for high school students. At Lunchtime Learning, local experts teach a business topic over lunch at the Chamber''s office.', '[{"kind": "website", "url": "https://stcloudareachamber.com/"}, {"kind": "facebook", "url": "https://www.facebook.com/SaintCloudAreaChamberofCommerce/"}, {"kind": "instagram", "url": "https://www.instagram.com/stcloudareachamber/"}]'::jsonb
where not exists (select 1 from public.places where entry_id = 'area-chamber-cloud-commerce-of-st');

insert into public.place_facts (entry_id, town, phone, other_names) values ('area-chamber-cloud-commerce-of-st', 'st-joseph-mn', null, array['St. Cloud Area Chamber']::text[])
on conflict (entry_id) do nothing;

update public.club_events set place_entry_id = 'area-chamber-cloud-commerce-of-st', lat = 45.55668, lng = -94.1691
 where source_name = 'St. Cloud Area Chamber of Commerce' and place_entry_id is null and lower(btrim(location)) = any (array['st. cloud area chamber of commerce', 'st. cloud area chamber']::text[]);

insert into public.host_entries (name, entry_id) values ('St. Cloud Area Chamber of Commerce', 'area-chamber-cloud-commerce-of-st') on conflict (name) do nothing;

insert into public.town_pages (town, slug, name, kind, source_name, organizer, entry_id, links, about) values
  ('st-joseph-mn', 'sartell-area-chamber-of-commerce', 'Sartell Area Chamber of Commerce', 'Chamber of commerce', 'Sartell Area Chamber of Commerce', true, 'sartell-area-chamber-of-commerce', '[{"kind": "website", "url": "https://www.sartellchamber.com/"}, {"kind": "facebook", "url": "https://www.facebook.com/SartellAreaChamber"}, {"kind": "instagram", "url": "https://www.instagram.com/sartellchamber_hvs/"}]'::jsonb, 'The Sartell Area Chamber of Commerce connects Sartell''s businesses with each other and with the community. It was founded in 1999 and has grown from 20 members to 200 since then. It holds a monthly meeting over lunch, and morning and evening mixers to meet other members. In 2016 it joined forces with Sartell''s Hospitality and Visitors Service to make the city''s businesses better known.')
on conflict (town, slug) do nothing;

insert into public.host_entries (name, entry_id) values ('Sartell Area Chamber of Commerce', 'sartell-area-chamber-of-commerce') on conflict (name) do nothing;

-- How the two agents answered.
insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split) values
  ('host_page', 'area-chamber-cloud-commerce-of-st|is_the_host', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'area-chamber-cloud-commerce-of-st|page_kind', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'area-chamber-cloud-commerce-of-st|spot', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'area-chamber-cloud-commerce-of-st|about', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'area-chamber-cloud-commerce-of-st|links', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'area-chamber-cloud-commerce-of-st|logo', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'area-chamber-cloud-commerce-of-st|photo', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'sartell-area-chamber-of-commerce|is_the_host', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'sartell-area-chamber-of-commerce|page_kind', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'sartell-area-chamber-of-commerce|spot', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'sartell-area-chamber-of-commerce|about', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'sartell-area-chamber-of-commerce|links', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'sartell-area-chamber-of-commerce|logo', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'sartell-area-chamber-of-commerce|photo', 'both', '[true, true]'::jsonb, 0, 'true', false);
