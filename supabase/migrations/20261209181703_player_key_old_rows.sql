-- After the reader writes a high school's players under Bound's athlete id (team-pages 06,
-- 20261209181509_player_key), the copies still keyed by the name go: only where the same player is already there
-- under Bound's id, so a team not read again keeps its players. No row was hidden when this ran.

delete from public.player_season_stats old
where old.pkey = old.name and old.source_url like 'https://www.gobound.com/%'
  and exists (select 1 from public.player_season_stats n
              where n.team_id = old.team_id and n.activity_id = old.activity_id and n.season = old.season
                and n.name = old.name and n.pkey <> n.name);
