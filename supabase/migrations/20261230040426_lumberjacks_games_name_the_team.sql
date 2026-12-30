-- A Lumberjacks game names the Granite City Lumberjacks as its host, with their page and Follow (Jesse's yes, 2026-12-29, BP app
-- watch-every-place 83), as 20261230022508 did for the Norsemen: private.card_host finds a team by its school_name and aliases.
update public.teams set aliases = array_append(aliases, 'Granite City Lumberjacks')
where id = 'granite-city-lumberjacks' and not 'Granite City Lumberjacks' = any (aliases);
