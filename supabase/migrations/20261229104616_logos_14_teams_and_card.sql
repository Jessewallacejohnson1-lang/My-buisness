-- Nine teams' logos and Holistic Flower Farm's Town card move to files made again (BP app logo-cutouts 14): loose
-- whisker tips, a broken bolt tip, a glow from the shine, a rough ring and sparkle, and three better files of the
-- clubs' and school's own. Two agents checked each one (rule both); Jesse's yes 2026-12-28. The files are in Storage
-- already and the old ones stay there: to undo, swap the two addresses in each line.
update public.teams set logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/albertville-anglers/logo-fc1d21a923.webp' where id = 'albertville-anglers' and logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/albertville-anglers/logo-ae509259aa.webp';
update public.teams set logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/bemidji/logo-1810ebb7ff.webp' where id = 'bemidji' and logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/bemidji/logo-ef80e24c91.webp';
update public.teams set logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/goodhue/logo-2a77aca537.webp' where id = 'goodhue' and logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/goodhue/logo-9162ed4298.webp';
update public.teams set logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/long-prairie-grey-eagle/logo-d9dcf679fc.webp' where id = 'long-prairie-grey-eagle' and logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/long-prairie-grey-eagle/logo-6b41f1f210.webp';
update public.teams set logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/mn-wilderness/logo-59f8c1efec.webp' where id = 'mn-wilderness' and logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/mn-wilderness/logo-b0fa355ab5.webp';
update public.teams set logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/north-lakes/logo-e1e0cf5d84.webp' where id = 'north-lakes' and logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/north-lakes/logo-7bd64a0a1a.webp';
update public.teams set logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/pillager/logo-0b420edb61.webp' where id = 'pillager' and logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/pillager/logo-4d19a0d08a.webp';
update public.teams set logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/pine-city/logo-b2d3c78659.webp' where id = 'pine-city' and logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/pine-city/logo-5818c14bcf.webp';
update public.teams set logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/spectrum/logo-b5c7ed3e71.webp' where id = 'spectrum' and logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/spectrum/logo-f767b7f25f.webp';
-- the card showed an older copy of the place's logo, its small white flowers see-through: it takes the place's new one
update public.place_photos set url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/st-joseph/holistic-flower-farm/logo-6ec559dd.webp' where id = 1357 and url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/st-joseph/holistic-flower-farm/logo-e678ea1faa.webp';
-- the two checks' answers, the 3 that stay as they are too
insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split) values
  ('logo-3d', 'logo-cutouts-14:goodhue', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('logo-3d', 'logo-cutouts-14:long-prairie-grey-eagle', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('logo-3d', 'logo-cutouts-14:austin-bruins', 'both', '[false, true]'::jsonb, 0, 'false', true),
  ('logo-3d', 'logo-cutouts-14:pillager', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('logo-3d', 'logo-cutouts-14:spectrum', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('logo-3d', 'logo-cutouts-14:pine-city', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('logo-3d', 'logo-cutouts-14:bemidji', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('logo-3d', 'logo-cutouts-14:albertville-anglers', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('logo-3d', 'logo-cutouts-14:mn-wilderness', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('logo-3d', 'logo-cutouts-14:north-lakes', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('logo-3d', 'logo-cutouts-14:orono', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('logo-3d', 'logo-cutouts-14:holistic-flower-farm', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('logo-3d', 'logo-cutouts-14:ross-nesbit-agencies', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('logo-3d', 'logo-cutouts-14:computer-repair-unlimited', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('logo-3d', 'logo-cutouts-14:five-star-transport-solutions', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('logo-3d', 'logo-cutouts-14:ami-auction', 'both', '[true, true]'::jsonb, 0, 'true', false);
