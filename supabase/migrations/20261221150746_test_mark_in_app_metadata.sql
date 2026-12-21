-- The Test mark moves to app_metadata (BP app docs/plans/loopholes, ticket 24). It was `"test": true` in user_metadata,
-- which any signed-in account writes for itself (PUT /auth/v1/user), so a neighbour could hide from neighbour search and
-- Friend suggestions while still seeing everyone. app_metadata is written only with the master key, as the admin flag
-- (20261107150329_admin_by_account.sql). `proof_accounts.py` sets the mark at make, and marks a simulator sign-up after
-- it; the app no longer sends it. A `test` left in anyone's user_metadata now means nothing.
--
--   Every account marked today keeps its mark: it is copied to app_metadata.
--   private.test_account    20261215213623_test_accounts_out_of_search.sql's, reading app_metadata.
--   private.neighbours      20261203035605_neighbours_count.sql's, reading app_metadata.
--
-- Roll back: those two migrations' definitions. The copied marks can stay: nothing else reads app_metadata's `test`.

update auth.users
set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"test": true}'::jsonb
where raw_user_meta_data -> 'test' = 'true'::jsonb;

create or replace function private.test_account(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select u.raw_app_meta_data -> 'test' = 'true'::jsonb from auth.users u where u.id = p_user), false)
$$;
revoke execute on function private.test_account(uuid) from public;

create or replace view private.neighbours as
  select u.id, coalesce(u.raw_app_meta_data -> 'admin' = 'true'::jsonb, false) as admin
  from auth.users u
  where not coalesce(u.is_anonymous, false)
    and not coalesce(u.raw_app_meta_data -> 'test' = 'true'::jsonb, false)
    and (u.banned_until is null or u.banned_until <= now());
revoke all on private.neighbours from public, anon, authenticated;
