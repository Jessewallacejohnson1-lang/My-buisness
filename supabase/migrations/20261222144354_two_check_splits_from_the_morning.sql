-- Two-checks' splits from the morning (BP app agent-architecture 28; Jesse's yes 2026-12-22 to an add-only change).
-- private.two_check_splits took rows only through a migration, but the cloud morning writes through REST, so its steps
-- that settle two helpers through sources/scripts/two_checks.py (audience, importance, game photos, place logos, the
-- feed judges, team logos, Event parts) kept no split. This one function takes two_checks.record's rows and inserts
-- them; the table stays shut to every API role (no read, no other write). `answers` and `verdict` come as JSON, the
-- verdict kept as its JSON text, as record_sql writes it. Adds only.
--
-- Roll back: drop function public.record_two_check_splits(jsonb).

create or replace function public.record_two_check_splits(p_rows jsonb)
returns int
language sql
security definer
set search_path = ''
as $$
  with added as (
    insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split)
    select r.agent, r.item, r.settle, coalesce(r.answers, '[]'), coalesce(r.down, 0),
           case when r.verdict is null or r.verdict = 'null'::jsonb then null else r.verdict::text end, r.split
    from jsonb_to_recordset(p_rows) as r(agent text, item text, settle text, answers jsonb, down int, verdict jsonb,
                                          split boolean)
    returning 1)
  select count(*)::int from added;
$$;
revoke all on function public.record_two_check_splits(jsonb) from public, anon, authenticated;
grant execute on function public.record_two_check_splits(jsonb) to watch, service_role;
