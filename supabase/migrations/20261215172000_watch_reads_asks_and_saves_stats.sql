-- The morning job's Watch key was refused twice every morning (BP app learning-loops, App health rows 122 and 123;
-- Jesse's yes 2026-12-15).
--
-- 1. The morning report's "Owners asking for a page" line (sources/scripts/morning.py ask_lines) reads open asks'
--    name and date. Watch had no grant and no policy on place_proposals. It reads only those three columns, and only
--    open asks: never who asked or how to reach them.
grant select (name, created_at, state) on public.place_proposals to watch;
create policy "watch reads open asks" on public.place_proposals for select to watch using (state = 'open');

-- 2. team_seasons.py upserts each player's line with merge-duplicates, so PostgREST updates every sent column,
--    the conflict key too. Watch could update the line's columns but not team_id, activity_id and season, so every
--    write since Dec 8 was refused. `hidden` stays out: a player taken off stays off.
grant update (team_id, activity_id, season) on public.player_season_stats to watch;
