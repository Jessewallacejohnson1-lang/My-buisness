insert into public.community_stories (news_id, why) values
  ('5423972f-dce7-48ea-9ea4-85fe633ea954'::uuid, 'two checks agreed')
on conflict (news_id) do nothing;
insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split) values
  ('community-stories', '991da413-f87f-4290-a418-8d9df929439a', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '5423972f-dce7-48ea-9ea4-85fe633ea954', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('community-stories', '701de5c0-bb46-4511-9d71-68809113c804', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '0354175a-a754-4015-b86c-d9d893a31c92', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '4ea703e8-7a89-49c8-8a2c-5799bc01b8a1', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'b827ebf2-724c-4ec1-be3c-51030a2fecaf', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'ce710ff4-a91e-4af4-bf35-95edbd88b5b8', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '0a35a5ce-cacf-46b8-a1ad-290877102da5', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '972d9ef7-da06-448c-b618-455c29b7585b', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'd745a7bb-b162-4d81-8ab7-6ee2c877a7ea', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'aa732323-3d45-44e4-8306-43c48d277d64', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '4a5162c3-50c1-4723-9f55-33fda3eeaba0', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'a87c1758-868e-4469-aad7-3760621f90c3', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '27f1ae87-c43f-4382-b358-a9d311b6d805', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'e93ec946-23cb-48d0-9689-5cad736546ae', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '0fb2c078-2f0d-4cb5-af77-2fc6140feaf4', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '00e575f8-5b67-479c-a266-2da0a740d9c3', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'f2d9f0bc-9f4e-479e-b228-36971d23161e', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'a19445c0-331c-46e9-abbf-5b75294aaf8f', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '9d6bac18-b000-438b-afe5-4eb11c3920db', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'c8259b2a-6c9f-488e-b02f-90d5fda20225', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '38040de8-8812-40c8-a064-c731226483e4', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'e06fb0e1-1cc6-4940-a529-6f2a7d13b308', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '72607d1e-8877-44dc-a0c9-cc8d7ed44521', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '4530b416-50fe-402e-ba12-13a8bfe8bdf0', 'both', '[false, false]'::jsonb, 0, 'false', false);
