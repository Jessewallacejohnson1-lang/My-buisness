-- Facebook friends kept (BP app docs/plans/friends, ticket 14; Jesse's yes at Check-in 1, 2026-12-14: "yes to all
-- 3"). Which Block Party accounts are Facebook friends with each other, so the Friends page's Facebook friends list
-- stays and grows as friends connect Facebook, with no Facebook token kept anywhere (friends 09 keeps none).
--
-- A pair is written only by the facebook-friends edge function, with the service key, from Facebook's own
-- /me/friends answer for the account that just connected: the friends who also connected Facebook here. Facebook's
-- friendship goes both ways, so one pair serves both people. Disconnect deletes the caller's pairs
-- (forget_facebook_friends); deleting the account deletes them through the cascade.

create table private.facebook_friends (
  a uuid not null references auth.users (id) on delete cascade,
  b uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (a, b),
  check (a < b)
);
create index facebook_friends_b_idx on private.facebook_friends (b);
revoke all on private.facebook_friends from public, anon, authenticated;

-- The edge function's write: the caller's pairs become exactly `p_friends`, so a Facebook friendship that ended, or a
-- friend who took back the friends permission, leaves the list at the next Connect.
create function public.save_facebook_friends(p_user uuid, p_friends uuid[])
returns void
language sql
security definer
set search_path = ''
as $$
  delete from private.facebook_friends f
  where p_user in (f.a, f.b)
    and (case when f.a = p_user then f.b else f.a end) <> all (coalesce(p_friends, '{}'));
  insert into private.facebook_friends (a, b)
  select least(p_user, x), greatest(p_user, x)
  from unnest(coalesce(p_friends, '{}')) x
  where x <> p_user
  on conflict do nothing;
$$;

-- The Facebook friends page: the search row's columns (private.neighbor_row), only people who may be found
-- (private.findable: no blocks either way, no banned, quiet or unnamed account), A to Z.
create function public.get_facebook_friends()
returns table (user_id uuid, display_name text, avatar_url text, since timestamptz,
               relation text, mutual_friends int, friends_since timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
begin
  return query
    with theirs as (
      select case when f.a = me then f.b else f.a end as person
      from private.facebook_friends f
      where me in (f.a, f.b)
    )
    select r.*
    from theirs t
    cross join lateral private.neighbor_row(me, t.person) r
    where private.findable(t.person)
    order by lower(r.display_name), r.user_id;
end;
$$;

-- Disconnect Facebook: the caller's pairs go at once (friends 09's answer).
create function public.forget_facebook_friends()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
begin
  delete from private.facebook_friends f where me in (f.a, f.b);
end;
$$;

revoke execute on function public.save_facebook_friends(uuid, uuid[]) from public, anon, authenticated;
grant execute on function public.save_facebook_friends(uuid, uuid[]) to service_role;
revoke execute on function public.get_facebook_friends(), public.forget_facebook_friends() from public, anon;
grant execute on function public.get_facebook_friends(), public.forget_facebook_friends() to authenticated;
