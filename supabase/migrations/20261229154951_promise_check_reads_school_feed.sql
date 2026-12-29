-- The nightly Promise check may read a school's page (BP app learning-loops 30 and 31).
--
-- The check (sources/scripts/promise_check.py) reads live as the dashboard's read role, supabase_read_only_user: it
-- reads every table and writes nothing, and runs a function only when the function is granted to it or to everyone.
-- public.school_feed is granted to the app's two roles alone, so the Promises that read a school's page as a
-- neighbour's phone does (supabase/promises/schools-and-teams) read "not checked" until this grant.
--
-- A migration that drops and remakes school_feed must grant it again: supabase/tests/promises.test.mjs runs each
-- check as this role and fails when it may not.
grant execute on function public.school_feed(uuid, integer, uuid[]) to supabase_read_only_user;
