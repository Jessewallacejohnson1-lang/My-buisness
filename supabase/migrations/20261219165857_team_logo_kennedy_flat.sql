-- logo-3d (BP app): Kennedy's team logo was lit twice (an older chrome K lit again), which melted its horse. It moves
-- to the school's own flat file, as drawn, 85% of its box, as Search shows it (Jesse, 2026-11-21 and 2026-12-19).
-- The old file stays in Storage, so the reverse is the same update with the two addresses swapped.
update public.teams set logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/kennedy/logo-b0c528a828.webp' where id = 'kennedy' and logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/kennedy/logo-fa86de2603.webp';
