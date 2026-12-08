-- The morning job's Watch key writes the team seasons (sources/scripts/team_seasons.py, BP app team-pages 01): it
-- reads the colleges' activities to know which to read, and adds or updates a season and each player's line. Never
-- `hidden`: a player taken off at a school's or a parent's ask stays off however often the page is read again.

grant select on public.team_activities to watch;
grant select, insert, update on public.team_seasons to watch;
grant select, insert on public.player_season_stats to watch;
grant update (uni, name, pos, stats, source_url, read_at) on public.player_season_stats to watch;

create policy "watch rows" on public.team_seasons to watch using (true) with check (true);
create policy "watch rows" on public.player_season_stats to watch using (true) with check (true);
