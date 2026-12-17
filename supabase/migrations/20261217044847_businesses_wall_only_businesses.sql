-- BP app: Search's Businesses wall shows only businesses (Jesse, 2026-12-16). These 17 churches, schools, public
-- places and clubs keep their logo (a search still finds them, their page still shows it) but leave the wall.
-- Back: update public.places set search_logo = search_logo - 'wall' where id in (<the same ids>);
update public.places set search_logo = search_logo || '{"wall": false}'::jsonb
where search_logo is not null and id in (
  '99d2b66f-0595-4db1-9f93-dea1b7ef365e', -- A New Direction
  'a92a1044-525a-4457-855d-e5f9b8ad0073', -- Church of Saint Joseph
  'ca5e86c5-0d61-45c7-bd08-b0ab97892463', -- College of Saint Benedict
  'ad585627-3db3-4222-9cdc-58c7ac1091d1', -- Episcopal House of Prayer
  '07685957-4965-43a1-92a4-94d9c158f917', -- Kennedy Community School
  'b424053a-b995-4941-bef6-f784f6d26da6', -- Resurrection Lutheran Church
  'd9f0ce3c-f1d6-429a-be50-3fad14419734', -- River of Life Church
  'eb9183fc-e63c-426c-9321-a0128375c7d9', -- Saint Benedict's Monastery
  'dbb59b00-0d35-47f1-bd38-86e76f999893', -- Saint John's Abbey
  '6ddc794a-efee-4d85-b3ea-37460ac82eb9', -- St Joe Rod and Gun Club
  'ad8f5dbe-07af-46a3-b76e-c2af9cbd6b33', -- St John the Baptist Parish
  '4602d253-49b9-41ff-8386-dabd6786791a', -- St. Cloud Area School District 742
  'a4c5cd52-7087-43f7-9ed3-f0c582c72b03', -- St. Joseph Catholic School
  'c8c5de45-203b-410b-838b-12f079c0e639', -- St. Joseph Community Food Shelf
  '6bf793c3-35ea-47a4-9977-7186d00ed946', -- St. Joseph Joes
  '1bd04170-3f6d-48ba-b4ed-174458ff2eba', -- St. Joseph Trailhead of Lake Wobegon Trail
  '43d7228e-1fe5-487a-a30a-f53065818e22'  -- United States Postal Service
);
