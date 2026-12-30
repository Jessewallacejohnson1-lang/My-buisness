-- The Ledger knows the Hunt (BP app watch-every-place 80): a Miss row and a run row may name `hunt`, as
-- 20261229162253_promise_answers.sql did for `departments`. It only adds: no row changes, and the morning's read
-- (public.learned_since) already gives every loop's rows.
--
-- Roll back: put the two checks back without `hunt` once no row names it.

alter table private.learned drop constraint learned_loop_check,
  add constraint learned_loop_check check (loop in ('town_data', 'agents', 'app_health', 'feedback', 'search', 'departments', 'hunt'));
alter table private.learned_runs drop constraint learned_runs_loop_check,
  add constraint learned_runs_loop_check check (loop in ('town_data', 'agents', 'app_health', 'feedback', 'search', 'departments', 'hunt'));
