-- A page for each host with coming Events and none (2026-12-29; BP app watch-every-place 73; Jesse, 2026-12-28:
-- "yes do all four strictly"). Two blind agents agreed on each part below; a part that split stays empty.
-- Written by BP app town-data-loop host_page.py. Logos and photos follow. Data only.

insert into public.places (entry_id, name, address, lat, lon, family, primary_type, types, source, about, links)
select 'jeanne-bs-tours', 'Jeanne B''s Tours', '124 1st Ave SE, St. Joseph, MN 56374', 45.562, -94.31488, 'business', 'travel_service', array['travel_service', 'business']::text[], 'registry', 'Jeanne B''s Tours is a Central Minnesota tour company that has offered guided motorcoach vacations, day trips and fly-out trips since 2019. Its tours run from one-day Daycations and two- to three-day Mini-cations to Extended Motorcoach Tours and Fly Out Tours. Jeanne started the company in July 2019, after more than 40 years in sales and years of leading motorcoach trips. It also holds Meet & Greet events, where travelers meet Jeanne and browse the tour catalog.', '[{"kind": "website", "url": "https://www.jeannebstours.com/"}, {"kind": "facebook", "url": "https://www.facebook.com/jeannebstoursandshoppe"}]'::jsonb
where not exists (select 1 from public.places where entry_id = 'jeanne-bs-tours');

insert into public.place_facts (entry_id, town, phone, other_names) values ('jeanne-bs-tours', 'st-joseph-mn', null, array['Jeanne B''s Tours and Shoppe', 'What Not''s Shoppe']::text[])
on conflict (entry_id) do nothing;

update public.club_events set place_entry_id = 'jeanne-bs-tours', lat = 45.562, lng = -94.31488
 where source_name = 'Jeanne B''s Tours' and place_entry_id is null and lower(btrim(location)) = any (array['jeanne b''s tours', 'jeanne b''s tours and shoppe', 'what not''s shoppe']::text[]);

insert into public.host_entries (name, entry_id) values ('Jeanne B''s Tours', 'jeanne-bs-tours') on conflict (name) do nothing;

insert into public.places (entry_id, name, address, lat, lon, family, primary_type, types, source, about, links)
select 'true-freedom-physical-therapy', 'True Freedom Physical Therapy', '106 2nd Ave NW Ste 2, St. Joseph, MN 56374', 45.56565, -94.32192, 'business', 'physical_therapy', array['physical_therapy', 'business']::text[], 'registry', 'True Freedom Physical Therapy is a cash-based physical therapy clinic inside WELL and Company in St. Joseph, with a second location in Sauk Centre. Founder Summer Erdmann, a Doctor of Physical Therapy with over 20 years of experience, specializes in women''s pelvic floor health, including prenatal and postpartum care. The clinic also treats joint, back and neck pain, osteoporosis, vertigo and dizziness, and does post-surgical rehabilitation.', '[{"kind": "website", "url": "https://www.truefreedomphysicaltherapy.com/"}, {"kind": "facebook", "url": "https://www.facebook.com/profile.php?id=100074248209303"}, {"kind": "instagram", "url": "https://www.instagram.com/truefreedomphysicaltherapy/"}]'::jsonb
where not exists (select 1 from public.places where entry_id = 'true-freedom-physical-therapy');

insert into public.place_facts (entry_id, town, phone, other_names) values ('true-freedom-physical-therapy', 'st-joseph-mn', null, array[]::text[])
on conflict (entry_id) do nothing;

update public.club_events set place_entry_id = 'true-freedom-physical-therapy', lat = 45.56565, lng = -94.32192
 where source_name = 'True Freedom Physical Therapy' and place_entry_id is null and lower(btrim(location)) = any (array['true freedom physical therapy']::text[]);

insert into public.host_entries (name, entry_id) values ('True Freedom Physical Therapy', 'true-freedom-physical-therapy') on conflict (name) do nothing;

-- How the two agents answered.
insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split) values
  ('host_page', 'jeanne-bs-tours|is_the_host', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'jeanne-bs-tours|page_kind', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'jeanne-bs-tours|spot', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'jeanne-bs-tours|about', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'jeanne-bs-tours|links', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'jeanne-bs-tours|logo', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'jeanne-bs-tours|photo', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'true-freedom-physical-therapy|is_the_host', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'true-freedom-physical-therapy|page_kind', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'true-freedom-physical-therapy|spot', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'true-freedom-physical-therapy|about', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'true-freedom-physical-therapy|links', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'true-freedom-physical-therapy|logo', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'true-freedom-physical-therapy|photo', 'both', '[true, true]'::jsonb, 0, 'true', false);
