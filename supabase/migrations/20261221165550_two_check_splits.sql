-- Two-checks' split record (BP app agent-architecture 10; Jesse's yes 2026-12-21 to a new table that only adds). One
-- row each time an agent's checks of one item are settled by sources/scripts/two_checks.py: what each check answered,
-- how many were down, the verdict, and whether they split, so splits can be counted per agent. The rows come in through
-- a caller's migration (two_checks.record_sql, e.g. Community stories in the morning report's), as the owner. No one in
-- the app reads them, so anon and authenticated get no grant (like private.learned).
create table private.two_check_splits (
  id      bigint generated always as identity primary key,
  agent   text not null,                 -- the calling agent, e.g. community-stories
  item    text not null,                 -- the item's id as the agent knows it
  settle  text not null,                 -- the rule: both or lower
  answers jsonb not null,                -- each check's answer as read (true/false, or a level)
  down    int not null default 0,        -- checks that failed or said nothing: then no verdict
  verdict text,                          -- true, false or a level; null when a check was down
  split   boolean not null,
  at      timestamptz not null default now()
);

alter table private.two_check_splits enable row level security;
revoke all on private.two_check_splits from anon, authenticated;
