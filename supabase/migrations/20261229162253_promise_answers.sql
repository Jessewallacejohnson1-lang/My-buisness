-- Each night's Promise answers, kept for the morning report (BP app learning-loops 30 and 32).
--
-- The Nightly job on Jesse's Mac runs the Promise check (sources/scripts/promise_check.py, no Claude) and keeps each
-- Promise's answer for the night: kept, broken (how many rows, up to 5 ids) or not checked (why). The Screen walk keeps
-- its screens' answers the same way. The morning job reads them as `watch` for the Learned block's Departments line.
-- It only adds:
--
--   private.promise_answers        one row per Promise and night
--   private.keep_promise_answers   the one write, as the owner (BP app .claude/skills/shared/promises.py)
--   public.learned_since           one more key, `promises`: each Promise's newest answer since p_since
--   learned_loop_check, learned_runs_loop_check   the Ledger's two lists of loops also take `departments`
--
-- No one in the app reads any of it, so anon and authenticated get no grant.
--
-- Roll back: put learned_since back from 20261212073059_learning_ledger.sql; drop private.keep_promise_answers and
-- private.promise_answers; put the two checks back without `departments` once no row names it.

-- 1. One row per Promise and night. `night` is the day in St. Joseph it was checked, so a check run twice in a day
-- keeps the newer answer. `nights` and `was` are written by keep_promise_answers from the Promise's row of the newest
-- night before: how many nights in a row it has had this answer (this one counted), and its answer that night before
-- (null on its first). Not checked is never kept: it has no count and always says why.
create table private.promise_answers (
  key        text not null,          -- <department>|<promise>, the Promise file's folder and name
  night      date not null,
  department text not null,
  sentence   text not null,
  answer     text not null check (answer in ('kept', 'broken', 'not checked')),
  count      int,                    -- the rows that break it
  ids        text[] not null default '{}' check (cardinality(ids) <= 5),
  why        text check (length(why) <= 200),  -- the database's words, never a row's
  still      text,                   -- a screen Promise's picture (the Screen walk, learning-loops 35)
  nights     int not null default 1,
  was        text,
  checked_at timestamptz not null,
  primary key (key, night),
  constraint promise_answers_count_fits check (coalesce(case answer when 'kept' then count = 0 when 'broken' then count > 0
                                                                    else count is null and why is not null end, false))
);
alter table private.promise_answers enable row level security;
revoke all on private.promise_answers from anon, authenticated;
grant select on private.promise_answers to watch;
create policy "watch rows" on private.promise_answers for select to watch using (true);

-- 2. The one write: a night's answers, each as promise_check.py --json gives it (key, department, sentence, answer,
-- count, ids, why; a screen's also `still`), checked at p_at. How many it kept. Only the owner runs it.
create function private.keep_promise_answers(p_at timestamptz, p_answers jsonb)
returns integer
language sql
security invoker
set search_path = ''
as $$
  with said as (
    select (p_at at time zone 'America/Chicago')::date as night, a ->> 'key' as key, a ->> 'department' as department,
           a ->> 'sentence' as sentence, a ->> 'answer' as answer, (a ->> 'count')::int as count,
           case when jsonb_typeof(a -> 'ids') = 'array'
                then (array(select jsonb_array_elements_text(a -> 'ids')))[1:5] else '{}' end as ids,
           left(a ->> 'why', 200) as why, a ->> 'still' as still
    from jsonb_array_elements(p_answers) a
  ), written as (
    insert into private.promise_answers
      (key, night, department, sentence, answer, count, ids, why, still, nights, was, checked_at)
    select s.key, s.night, s.department, s.sentence, s.answer, s.count, s.ids, s.why, s.still,
           case when b.answer = s.answer then b.nights + 1 else 1 end, b.answer, p_at
    from said s
    left join lateral (select o.answer, o.nights from private.promise_answers o
                       where o.key = s.key and o.night < s.night order by o.night desc limit 1) b on true
    on conflict (key, night) do update set
      department = excluded.department, sentence = excluded.sentence, answer = excluded.answer, count = excluded.count,
      ids = excluded.ids, why = excluded.why, still = excluded.still, nights = excluded.nights, was = excluded.was,
      checked_at = excluded.checked_at
    returning 1
  )
  select count(*)::int from written
$$;
revoke execute on function private.keep_promise_answers(timestamptz, jsonb) from public, anon, authenticated;

-- 3. The Ledger knows the Department loop: a Miss row and a run row may name `departments`.
alter table private.learned drop constraint learned_loop_check,
  add constraint learned_loop_check check (loop in ('town_data', 'agents', 'app_health', 'feedback', 'search', 'departments'));
alter table private.learned_runs drop constraint learned_runs_loop_check,
  add constraint learned_runs_loop_check check (loop in ('town_data', 'agents', 'app_health', 'feedback', 'search', 'departments'));

-- 4. The Learned block's read, as 20261212073059_learning_ledger.sql made it, plus `promises`: each Promise's newest
-- answer checked since p_since (none: the Promise check did not run). Its grants stay as they are.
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
    'loops', coalesce((select jsonb_agg(distinct r.loop) from private.learned_runs r), '[]'),
    'promises', coalesce((select jsonb_agg(to_jsonb(p) order by p.key)
                          from (select distinct on (a.key) a.* from private.promise_answers a
                                where a.checked_at >= p_since order by a.key, a.night desc) p), '[]'))
$$;
