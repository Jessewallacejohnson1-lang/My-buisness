-- The Learning loops' ledger (BP app learning-loops 02). One row per Miss a loop found and what it did about it, and
-- one row per loop run. Only the nightly job on Jesse's Mac writes them, through BP app's
-- .claude/skills/shared/ledger.py (Composio's SQL tool, as the owner). The morning run reads them as `watch` for the
-- report's Learned block, through learned_since: the API serves only schema public. No one in the app reads them,
-- so anon and authenticated get no grant.

-- 1. One row per loop and key. A Miss on a `fixed` row that came after the fix is a Repeat: repeats + 1, repeated_at,
-- and `new` again (ledger.py's add). judged_at: when the undo step read the fix against the morning run after it and
-- kept it (06); any mark clears it, so a fix is read once.
create table private.learned (
  id          bigint generated always as identity primary key,
  loop        text not null check (loop in ('town_data', 'agents', 'app_health', 'feedback', 'search')),
  kind        text not null,
  key         text not null,
  seen_at     timestamptz not null,
  quote       text check (length(quote) <= 200),
  status      text not null default 'new' check (status in ('new', 'fixed', 'undone', 'waiting', 'stopped', 'ticket')),
  fix         text,                -- the commit sha or migration name
  check_path  text,                -- the test, script or hook that fails if the Miss comes back
  undo        text,                -- the command or SQL that undoes the fix
  review      text check (review in ('agree', 'disagree')),  -- the second agent's answer
  note        text check (length(note) <= 300),              -- why it waits, why it was undone, what was tried
  repeats     int not null default 0,
  repeated_at timestamptz,
  judged_at   timestamptz,
  updated_at  timestamptz not null default now()
);
create unique index learned_loop_key on private.learned (loop, key);

-- 2. One row per loop run: the week's Claude use before and after, in whole percent.
create table private.learned_runs (
  id         bigint generated always as identity primary key,
  loop       text not null check (loop in ('town_data', 'agents', 'app_health', 'feedback', 'search')),
  started_at timestamptz not null default now(),
  ended_at   timestamptz,
  use_before int,
  use_after  int,
  misses     int,                 -- the Miss lines the loop's finder printed (the Learned block's "in")
  fixed      int,                 -- the keys it marked fixed
  note       text
);

alter table private.learned enable row level security;
alter table private.learned_runs enable row level security;
revoke all on private.learned, private.learned_runs from anon, authenticated;
grant select on private.learned, private.learned_runs to watch;
create policy "watch rows" on private.learned for select to watch using (true);
create policy "watch rows" on private.learned_runs for select to watch using (true);

-- 3. The Learned block's read (morning.py finish as watch; BP app's sheet.py review as the read-only role): the rows
-- changed since p_since and every row still waiting or stopped (they wait for Jesse until he answers), the runs of the
-- last 7 days too (the loops' share of the week's Claude use, which resets Friday 5 AM), and every loop that has ever
-- run (one with no run since says "did not run"). Security invoker, so it reads with the caller's grants.
create or replace function public.learned_since(p_since timestamptz)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select jsonb_build_object(
    'learned', coalesce((select jsonb_agg(to_jsonb(l) order by l.id) from private.learned l
                         where l.updated_at >= p_since or l.status in ('waiting', 'stopped')), '[]'),
    'runs', coalesce((select jsonb_agg(to_jsonb(r) order by r.id) from private.learned_runs r
                      where r.started_at >= least(p_since, now() - interval '7 days')), '[]'),
    'loops', coalesce((select jsonb_agg(distinct r.loop) from private.learned_runs r), '[]'))
$$;
revoke execute on function public.learned_since(timestamptz) from public, anon, authenticated;
grant execute on function public.learned_since(timestamptz) to watch;
-- The read-only role reads every table already. Live only; the tests have no such role.
do $$ begin
  if exists (select 1 from pg_roles where rolname = 'supabase_read_only_user') then
    grant execute on function public.learned_since(timestamptz) to supabase_read_only_user;
  end if;
end $$;
