-- A game only SIDEARM's push carries now gets the backup's turn too: the push brings the score but no player lines,
-- and a CSB home game's feed has no id ("game_id=", 2026-12-05 at tip-off), so no school file reads it. Without this
-- CSB vs St. Olaf (Dec 5) went live with no stats. The backup still skips a game its school file carries, and the
-- database never lets its cached file move a score backward (BP app game-card 44).
create or replace function public.live_backup_turn(p_events uuid[], p_now timestamp with time zone default now())
 returns uuid
 language sql
 stable security definer
 set search_path to ''
as $function$
  select g.id
  from unnest(p_events) as g (id)
  where not exists (select 1 from private.live_reads r where r.event_id = g.id and r.source = 'school'
                      and r.scored_at > p_now - interval '3 minutes')
  order by (select r.tried_at from private.live_reads r where r.event_id = g.id and r.source = 'backup') nulls first, g.id
  limit 1
$function$;
