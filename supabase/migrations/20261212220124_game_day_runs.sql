-- The Game watch's day runs (BP app learning-loops 27). The day job on Jesse's Mac (BP app
-- .claude/skills/shared/game_day.py, launchd every 15 minutes, 6 AM to 8 PM) checks each of tomorrow's games once from
-- 9 AM (day_before) and each game in its last 2 hours 15 minutes (two_hours), tries the safe fixes, and writes one row
-- per game and slot here as the owner (bp_db's SQL tool). A slot run again updates its row.
-- Each run first writes every due slot as started, before any model run, then done with what it found.
-- Ticket 28 reads it from the database: a game 1 hour 45 minutes from its start with no two_hours row (started or
-- done) means the Mac slept; left_why says why a game will still fail; capped, that the day's 3 tries were used.
create table private.game_day_runs (
  event_id uuid not null references public.club_events (id) on delete cascade,
  slot     text not null check (slot in ('day_before', 'two_hours')),
  state    text not null default 'done' check (state in ('started', 'done')),  -- started: the run is on it now
  ran_at   timestamptz not null default now(),
  fixed    int not null default 0,  -- the game's Misses the run fixed
  tried    int not null default 0,  -- the fixes it tried, worked or not (the day's 3 count these)
  left_why jsonb check (jsonb_typeof(left_why) = 'array'),  -- null: nothing left; else [{check, why, miss}] per Miss left
  capped   boolean not null default false,  -- a fix it needed was past the day's 3
  primary key (event_id, slot)
);

alter table private.game_day_runs enable row level security;
revoke all on private.game_day_runs from anon, authenticated;
grant select on private.game_day_runs to watch;
create policy "watch rows" on private.game_day_runs for select to watch using (true);
