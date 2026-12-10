-- BP app thin-places 04: the first take-out (Jesse's yes, 2026-12-10, "take out sooner"). 39 Thin places leave
-- Search's browse, Places to try and Follow's circles; typing still finds each and its page opens (thin-places 03).
-- Each has 2 or fewer of photo, hours, About and logo, no Event in 6 months or coming up, no follower, no Owner, and
-- community value 1 or 2; each had one try at every missing part (come-back 04, thin-places 02). The list Jesse saw:
-- https://claude.ai/artifact/XKwGq6R7vnNhkiDJdQs2u5. Kept: Elite Refrigeration, J.G. Auto Detail, KD Performance
-- Horses and Mark's Wallcoating, whose logos come next. Only a Place still unmarked and open is touched.
-- Undo one: update public.places set thin_at = null where id = '<id>';
update public.places set thin_at = now()
 where thin_at is null and closed_at is null
   and id in (
  '484884fd-04f8-41b9-854e-2df977395443',  -- Adara Home Health
  '22a24796-192c-4f04-bce9-61f3ff8e5756',  -- Best-Way Fabricating
  '193253a9-4d70-4066-baa5-c871502b7ebc',  -- C & L Excavating Inc
  'f9c8c12e-bbd9-466c-aaad-0fd7ab65e7ef',  -- Carlson Crossing Townhomes
  '2a3c426a-299e-462e-a78c-6b09988d9ffe',  -- Central Canvas Manufacturing
  '9d4fd116-dc1f-41c2-be0f-e7a811f59d65',  -- Central Minnesota Prefinish
  '3589fb91-cad0-4f34-826f-2506ad0783e9',  -- Curtis Marketing Group
  '0e9a700e-9524-48c4-9506-301651151e4b',  -- Dancing Bears Company B&B
  '239ff7cd-547c-408c-bf33-abf6dbc2faa2',  -- Diamond Energy Systems
  '33656946-00ef-429a-b864-07f92f2a1c51',  -- Flaten Taxidermy
  '5d79f380-9342-43ba-a167-bb4e578c2ebc',  -- Gold Country Trucking
  '5cf1fecf-25e0-44a0-a1d4-fa796f3a494f',  -- Golden Rule Real Estate
  'e507b2ec-b8cf-4653-8260-4eeb2556a174',  -- Heartland Door Sales Inc
  '4b4dc45e-cf1c-4951-9b53-12cc5dbed0a1',  -- Heymans Design
  '76c821f0-bc35-4bad-a706-f4f58be82d3b',  -- Impressions Hair Studio
  'd6f8e86a-b1a2-47df-8840-4fa9329a30aa',  -- Jet Black
  '83c5e2ee-26dc-455c-87a4-5199effe24e4',  -- K & L Lawncare
  '2e814d70-43fd-412e-ba61-515221351b14',  -- K Welz Counseling and Coaching
  '97a3b4b6-f310-4f39-8253-b7db2926d9b6',  -- Keltic Konstruction
  '6099b965-5720-4596-b9fa-a587d5de20a8',  -- Leaps and Bounds Childcare & Preschool
  '062aa60c-6a7d-4ceb-b403-69203b9e33b9',  -- Little Shop Welding & Repair
  '7232fa5a-c0fc-4e17-b3a3-2db3f1f4666c',  -- Metro Plumbing & Heating, Inc.
  '12011604-44c0-465b-b43d-b23138899f1e',  -- Mike's Electric
  '56f21f83-3d64-4bd4-8c6a-a2cb5d1261f6',  -- Mortgages on Main
  '0bfbab6c-b800-4e4a-b9bf-94858eee18ba',  -- NAMI Solutions, Inc.
  'a6e854dd-632e-4e84-a6e5-2ce40c753af5',  -- Omann Insurance Agency, LLC
  '988787e8-f9f9-436f-a43d-11fca22dedc6',  -- Paquin Seasonal/Self Storage
  'a61cb1e2-e4ea-4247-97f3-7c10fe872183',  -- Petrek Law Office
  'd8e5c579-90a7-48bf-aae0-a737b6c10a23',  -- Piper's Plumbing
  '714403af-71bd-413e-9b9f-cd762312323c',  -- Prairiescapes
  'b370e75b-0fcc-41be-91df-0b26b41e76a2',  -- RJ's Auto Repair
  'b921ba1f-b236-47af-8aa9-4c7eb8ad3259',  -- St Joe Mini-Storage
  'f50c9b5f-fc19-4cbc-a8d4-9fedfce1a5db',  -- St Joseph Manufactured Home Community
  '34b0022c-cd8c-452e-9099-fd723fcb94a8',  -- St. Cloud Acoustics
  '721841a0-fed3-4027-8677-08ceeb993dc5',  -- Straight And Square Distributing Llc
  '64b7fce1-f3df-473f-b8ca-3cee24b5c07a',  -- Truck & Trailer 24HR Mobile Repair
  '15b6a2b8-92df-414f-8dc4-dee05e1aff5e',  -- Wendy Loso
  'becbd249-198e-4ff9-ad24-2b2b9bc0b589',  -- West Apartments
  'ece69fcd-c1f1-4dcf-acfa-57a4bb5e80d7'  -- YOUnique Wellness
 );
