-- BP app source-registry: the Paramount Center for the Arts, The Ledge Amphitheater and Avon Hills Folk School go on
-- Search's Businesses wall (Jesse, 2026-12-31: "You can add them to the business wall."). His own exception to the
-- businesses-only rule of 2026-12-16; it undoes 20261231153105 for the first two. A row with no `wall` key is on
-- the wall (SearchModel: `row.wall ?? true`), and the morning's remake keeps a row's keys as stored. Data only.
-- Back: update public.places set search_logo = search_logo || '{"wall": false}'::jsonb
--   where search_logo is not null
--     and entry_id in ('paramount-center-for-the-arts', 'the-ledge-amphitheater', 'avon-hills-folk-school');
update public.places set search_logo = search_logo - 'wall'
where search_logo is not null
  and entry_id in ('paramount-center-for-the-arts', 'the-ledge-amphitheater', 'avon-hills-folk-school');
