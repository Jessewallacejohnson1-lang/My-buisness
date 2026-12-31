-- BP app source-registry: Search's Businesses wall shows only businesses (Jesse, 2026-12-16; logo-3d rule 4). The
-- morning gave the Paramount Center for the Arts (a nonprofit) and The Ledge Amphitheater (the City of Waite Park's
-- venue) their logos on 2026-12-31. Both keep the logo (a search still finds them, their page still shows it) and
-- leave the wall. Jesse was told on 2026-12-30. Data only.
-- Back: update public.places set search_logo = search_logo - 'wall'
--   where entry_id in ('paramount-center-for-the-arts', 'the-ledge-amphitheater');
update public.places set search_logo = search_logo || '{"wall": false}'::jsonb
where search_logo is not null
  and entry_id in ('paramount-center-for-the-arts', 'the-ledge-amphitheater');
