-- The Game watch's day runs (BP app learning-loops 27). The day job on Jesse's Mac (BP app
-- .claude/skills/shared/game_day.py, launchd every 15 minutes, 6 AM to 8 PM) checks each of tomorrow's games once from
-- 9 AM (day_before) and each game in its last 2 hours 15 minutes (two_hours), tries the safe fixes, and writes one row
-- per game and slot here as the owner (bp_db's SQL tool). A slot run again updates its row.
-- Ticket 28 reads it from the database: a game 1 hour 45 minutes from its start with no two_hours row means the Mac
-- slept; left_why says why a game will still fail; capped, that the day's 3 fixes were used.
create table private.game_day_runs (
  event_id uuid not null references public.club_events (id) on delete cascade,
  slot     text not null check (slot in ('day_before', 'two_hours')),
  ran_at   timestamptz not null default now(),
  fixed    int not null default 0,  -- the game's Misses the run fixed (the day's 3 count these)
  left_why text,                    -- null: nothing left; else each Miss left: "<check>: <why not fixed>: <the Miss>"
  capped   boolean not null default false,  -- a fix it needed was past the day's 3
  primary key (event_id, slot)
);

alter table private.game_day_runs enable row level security;
revoke all on private.game_day_runs from anon, authenticated;
grant select on private.game_day_runs to watch;
create policy "watch rows" on private.game_day_runs for select to watch using (true);
