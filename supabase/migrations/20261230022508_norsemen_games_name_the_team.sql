-- A Norsemen game names the St. Cloud Norsemen as its host, with their page and Follow (Jesse, 2026-12-29: "Yes to both", BP app
-- watch-every-place 83). private.card_host finds a team by its school_name and aliases; the team held "St Cloud Norsemen", its games
-- say "St. Cloud Norsemen".
update public.teams set aliases = array_append(aliases, 'St. Cloud Norsemen')
where id = 'st-cloud-norsemen' and not 'St. Cloud Norsemen' = any (aliases);
