-- Data audit 2026-11-29: field fixes two separate agent checks agreed on (Jesse's yes, 2026-11-29).
-- Ticket: BP app docs/plans/data-audit/issues/01-05.

-- EV-01: six full or closed Monastery retreat dates (sbm.osb.org: "Registration is filled" / "closes Nov 24").
update public.club_events set signups_closed_by = 'page', price = '$80 for the series'
where id in ('a0ac16ed-ea10-4578-98b4-08baaee6491c','69572705-f727-4cfe-9ac8-231c5bb67948','424ce4a4-5547-444c-9dee-9da80b16e538',
             'cb01fb87-3481-426b-be65-807b8f19c40b','a7f1ccbd-8438-44c9-b26d-c1393e672099','0a6ec453-3462-458c-8a24-399078244f4a')
  and title ilike '%ladder%';
update public.club_events set signups_closed_by = 'page', price = '$60 for the series'
where id in ('a0ac16ed-ea10-4578-98b4-08baaee6491c','69572705-f727-4cfe-9ac8-231c5bb67948','424ce4a4-5547-444c-9dee-9da80b16e538',
             'cb01fb87-3481-426b-be65-807b8f19c40b','a7f1ccbd-8438-44c9-b26d-c1393e672099','0a6ec453-3462-458c-8a24-399078244f4a')
  and title ilike '%sacred pause%';

-- EV-05: Legion membership meeting, Dec 22, 7 PM (the Post's calendar).
update public.club_events set start_time = '7 PM' where id = 'df88694c-8378-45e3-88bf-b57c73e48afd';

-- EV-07: one concert, one title (csbsju music page).
update public.club_events set title = 'Christmas with Saint Ben''s & Saint John''s'
where id in ('4780b81d-aa6f-4770-85db-717ed0da00c7','d1fd4802-67b6-4798-b3bb-31ea548aab57','7447b820-147d-4c1d-b48b-4575c82972f6');

-- GM-03: Dec 5 St. Olaf games (gobennies 1 p.m., gojohnnies 5 p.m.).
update public.club_events set start_time = '1 PM' where id = '9ce196e5-dbd5-4f7f-b6c4-6db312bfff90';
update public.club_events set start_time = '5 PM' where id = 'a061c501-2706-46e0-90ca-89d45ddbe5f3';

-- NW-01: News about a day that is over leave after that day.
update public.board_items set ends_on = '2026-11-26' where id = '7895c529-4709-4127-ad77-f37db7db52ce';
update public.board_items set ends_on = '2026-11-27' where id in ('76619a1d-df91-4e24-8b1f-be368bc08009','570a0b63-7d19-458a-87bb-34612f115dbe',
  '92a3da53-7b3c-4889-a0e6-7aeaca1158e5','18a8e63e-a71c-4036-8f45-2ef1b46f2020');
update public.board_items set ends_on = '2026-11-29' where id in ('479d90c3-ae1e-47c7-ab31-f416629a38e9','95d23d42-222e-4f1b-8ffa-eb30da7f75c3');

-- PL-01: Astech closes 4:30 PM, not AM.
update public.places set hours = jsonb_build_object('mon','[["08:00","16:30"]]'::jsonb,'tue','[["08:00","16:30"]]'::jsonb,
  'wed','[["08:00","16:30"]]'::jsonb,'thu','[["08:00","16:30"]]'::jsonb,'fri','[["08:00","16:30"]]'::jsonb,'sat','[]'::jsonb,'sun','[]'::jsonb)
where entry_id = 'astech';

-- PL-02: map pins (each was 0.6 to 2 km off).
update public.places set lat = 45.57133, lon = -94.31736 where entry_id = 'st-joseph-farmers-market';
update public.places set lat = 45.56811, lon = -94.32009 where entry_id = 'johns-taco';
update public.places set lat = 45.55919, lon = -94.32126 where entry_id = 'arts-benedicta-center';

-- PL-03: addresses.
update public.places set address = '2850 Abbey Plaza, Collegeville, MN 56321' where entry_id = 'sju';
update public.places set address = '26715 County Road 39, Freeport, MN 56331' where entry_id = 'hemker-park-zoo';
update public.places set address = '308 College Cir, St. Joseph, MN 56374' where entry_id = 'mill-stream-village';

-- PL-04: one business, two names; keep truck-accessories-direct, full-circle-water, tcc-materials.
update public.places set closed_at = now()
where entry_id in ('north-central-distributing','pristine-environmental','king-of-hearths') and closed_at is null;

-- PL-05, PL-06: website buttons to the Place's own page.
update public.places p set links = (
  select jsonb_agg(case when l->>'kind' = 'website' then jsonb_set(l, '{url}', to_jsonb(v.url)) else l end)
  from jsonb_array_elements(p.links) l)
from (values
  ('arlington-place-of-st-joseph','https://www.legacycarehome.com/locations/arlington-place'),
  ('kidstop','https://www.bgcmn.org/kidstop/'),
  ('rivers-bend-cottage-homes','https://www.athomeapartments.com/community/rivers-bend-cottage-homes/'),
  ('snap-fitness','https://www.snapfitness.com/us/gyms/st-joseph-mn'),
  ('adam-mcarthur-agency','https://www.amfam.com/agents/minnesota/saint-joseph/adam-mcarthur'),
  ('china-one','https://chinaone.restaurant888.com/')) v(entry, url)
where p.entry_id = v.entry;
update public.places p set links = coalesce((select jsonb_agg(l) from jsonb_array_elements(p.links) l where l->>'kind' <> 'website'), '[]'::jsonb)
where entry_id = 'hair-salon-styles-uptown';

-- PL-08: from the Nov 17 list.
update public.places set closed_at = now() where entry_id = 'winters-family-chiropractic' and closed_at is null;
update public.places set address = '75 Callaway St E, St. Joseph, MN 56374' where entry_id = 'department-joseph-police-st';
update public.places set address = '1201 2nd St S, Waite Park, MN 56387' where entry_id = 'st-cloud-area-school-district-742';
update public.places set name = 'JK Monuments LLC' where entry_id = 'jk-monuments';

-- PL-09: winter hours.
update public.places set hours = hours || '{"season": ["04-01", "10-31"]}'::jsonb where entry_id = 'north-table';
update public.places set hours = hours || '{"sat": [["12:00", "21:00"]], "sun": [["12:00", "18:00"]]}'::jsonb
where entry_id = 'milk-and-honey-ciders';

-- GM-08: Legion Auxiliary meets at 6 PM (the Post's /auxiliary page).
update public.clubs set meets = '[{"days": ["tue"], "time": "18:00", "weeks": [1], "what": "Meeting"}]'::jsonb,
  schedule = '1st Tuesdays at 6 PM', description = replace(description, 'at 6:30 p.m.', 'at 6 p.m.')
where id = 'e5f7123d-b009-4e46-a9d5-d7fadd43cbfe';

-- PH-02, PH-08: an early-fall outdoor photo on four indoor December markets, and an App Store screenshot.
update public.place_photos set status = 'retired' where id in (679, 680, 683, 684, 1602) and status = 'live';
