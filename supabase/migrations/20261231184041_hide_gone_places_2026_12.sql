-- Places Apple Maps can't see that Google Maps and an agent's separate research both call gone (BP app
-- watch-every-place 33, the monthly check). Registry entries retired. None has Events in the last 90 days or ahead.
-- Undo one: set its closed_at back to null (no apple_place_id, so the morning won't hide it again).

-- K & L Lawncare: Google: not found; agent: gone
update public.places set closed_at = now() where id = '83c5e2ee-26dc-455c-87a4-5199effe24e4' and closed_at is null;
-- Jet Black: Google: another town; agent: gone. The tool kept it because its Notes name Jesse (about its
-- Facebook page); his yes to hide both, 2026-12-31.
update public.places set closed_at = now() where id = 'd6f8e86a-b1a2-47df-8840-4fa9329a30aa' and closed_at is null;
insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split) values
  ('gone places', '2fcf630e-661d-4a39-96f1-e29f3def026c', 'both', '[true, false]'::jsonb, 0, 'false', true),
  ('gone places', '1bf63864-9c91-4b28-9ce0-d01abeb7696b', 'both', '[true, false]'::jsonb, 0, 'false', true),
  ('gone places', 'cc5cf7ef-2f3a-477f-a1e2-f26c4fd4178e', 'both', '[true, false]'::jsonb, 0, 'false', true),
  ('gone places', '0afa5fe5-4429-482c-9a66-1babcadb17ab', 'both', '[true, false]'::jsonb, 0, 'false', true),
  ('gone places', 'd6f8e86a-b1a2-47df-8840-4fa9329a30aa', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('gone places', 'b8088f9f-a0b8-44ee-a63c-6242e10fe4d8', 'both', '[true, false]'::jsonb, 0, 'false', true),
  ('gone places', '83c5e2ee-26dc-455c-87a4-5199effe24e4', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('gone places', '46c878e9-02c7-4b98-875e-b0256eb60265', 'both', '[true, false]'::jsonb, 0, 'false', true),
  ('gone places', '5c9fe168-93be-4497-b790-f815fe3ea3a9', 'both', '[true, false]'::jsonb, 0, 'false', true),
  ('gone places', '6bf793c3-35ea-47a4-9977-7186d00ed946', 'both', '[true, false]'::jsonb, 0, 'false', true),
  ('gone places', 'b69f0ecb-e938-45a8-861b-87ce92a01710', 'both', '[true, false]'::jsonb, 0, 'false', true),
  ('gone places', 'e958dbc4-9fbb-44f4-8417-8ca103a3d8da', 'both', '[true, false]'::jsonb, 0, 'false', true);
