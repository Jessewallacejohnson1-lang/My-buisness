-- Source names that are a Place's own (BP app docs/plans/business-accounts, ticket 08; Jesse, 2026-12-06: "yes"). Their
-- Events arrived under a name no Place or page carried, so the card's Host mark fell to the venue and its logo to a
-- letter. Each line names the Place it is (`private.card_host`, `private.host_picture`).
--
-- Not here: "CSB SJU Music" and "City of St. Joseph, MN" belong to pages, which a host name can't point at; and
-- "Lacey Eidem Art" has a studio but no Place yet.
insert into public.host_entries (name, entry_id) values
  ('Blooming Buds', 'blooming-buds-dispensary'),
  ('WR Home & Clothing Co.', 'home-r-w'),
  ('Kay''s Kitchen', 'kays-kitchen'),
  ('Heim-kins Rescued Treasures', 'heim-kins-rescued-treasures'),
  ('Mission Nutrition', 'mission-nutrition'),
  ('Wildwood Ranch Maple Syrup', 'wildwood-ranch-maple-syrup'),
  ('Amy Hedtke-State Farm Insurance Agent', 'amy-farm-hedtke-state'),
  ('Resurrection Lutheran Church Craft Fair', 'resurrection-lutheran-church'),
  ('Golden Hour Wellness', 'golden-hour-tanning'),
  ('Second Sunday Events at Rolling Ridge', 'rolling-ridge-wedding-event-center'),
  ('Spirituality Center', 'benedict-of-of-order-sisters-st'),
  ('St. John''s University', 'sju'),
  ('Saint John''s University Alumni Association', 'sju')
on conflict (name) do nothing;
