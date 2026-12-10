-- A player is kept by a key that isn't the name (BP app team-pages 06). Two sisters on Sauk Rapids-Rice girls soccer
-- are both "S. Bauer" (Jesse's yes, 2026-12-08: both show as "S. Bauer", the shirt number tells them apart), so the
-- name can't be the key: a high school player's key is Bound's athlete id, a college's is the name. `hidden` then
-- follows the athlete. Rows already live keep their name as their key; the morning's next read of a high school
-- writes its players under Bound's id, and 20261209181703_player_key_old_rows takes the name-keyed copies out.

alter table public.player_season_stats add column pkey text;
update public.player_season_stats set pkey = name;
alter table public.player_season_stats alter column pkey set not null;
alter table public.player_season_stats drop constraint player_season_stats_team_id_activity_id_season_name_key;
alter table public.player_season_stats add constraint player_season_stats_player
  unique (team_id, activity_id, season, pkey);
comment on column public.player_season_stats.pkey is
  'The player: Bound''s athlete id for a high school, the name for a college (team-pages 06).';

grant update (pkey) on public.player_season_stats to watch;
