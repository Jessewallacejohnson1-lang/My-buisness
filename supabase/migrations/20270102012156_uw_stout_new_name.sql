-- UW-Stout became UW-Stout Polytechnic in June 2026 (Board of Regents, June 4). SJU's schedule writes the new name, so the
-- reader made a second team with no logo, and UW-Stout Polytechnic Hockey vs SJU (Jan 8) stayed out of the Town feed
-- (BP app backlog 172). One team again: `uw-stout`, with its logo, goes by both names, and the next read finds it by the new one.
update public.teams set aliases = array_append(aliases, 'UW-Stout Polytechnic')
where id = 'uw-stout' and not 'UW-Stout Polytechnic' = any (aliases);

-- private.game_waits_for_logos shows a waiting game once both its teams have a logo.
update public.club_events set team_ids = array_replace(team_ids, 'uw-stout-polytechnic', 'uw-stout')
where 'uw-stout-polytechnic' = any (team_ids) and exists (select 1 from public.teams where id = 'uw-stout');

-- The second row had no logo, no season, no player and no follower (read live 2027-01-01). It goes only while no game names it.
delete from public.teams t where t.id = 'uw-stout-polytechnic' and t.logo_url is null
  and not exists (select 1 from public.club_events e where t.id = any (e.team_ids));
