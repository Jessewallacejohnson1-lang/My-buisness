-- Pine City's logo takes its shine back, on the file with the ring mended (BP app logo-cutouts 14). The run's first
-- file showed it as drawn; a taste line (2026-11-20) says a team's mark has the shine, and nothing showed the shine
-- harmed it. Two new agent checks said yes (rule both); Jesse's yes 2026-12-28. Both older files stay in Storage:
-- to undo, swap the two addresses.
update public.teams set logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/pine-city/logo-084fb24ea1.webp' where id = 'pine-city' and logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/pine-city/logo-b2d3c78659.webp';
-- these checks' answers, and round one's two noes on the three logos that were changed and checked again
insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split) values
  ('logo-3d', 'logo-cutouts-14:pine-city:shine', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('logo-3d', 'logo-cutouts-14:pine-city:round-1', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('logo-3d', 'logo-cutouts-14:holistic-flower-farm:round-1', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('logo-3d', 'logo-cutouts-14:computer-repair-unlimited:round-1', 'both', '[false, false]'::jsonb, 0, 'false', false);
