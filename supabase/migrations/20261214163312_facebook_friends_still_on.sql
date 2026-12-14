-- The Facebook friends page lists only people who still have Facebook on their account (BP app docs/plans/friends,
-- ticket 14, review). Disconnect unlinks Facebook first and forgets the pairs second; when that second call never
-- lands, the pairs stay, and without this the person still showed on their friends' pages after the dialog said
-- the list goes.
create or replace function public.get_facebook_friends()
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
      and exists (select 1 from auth.identities i where i.user_id = t.person and i.provider = 'facebook')
    order by lower(r.display_name), r.user_id;
end;
$$;
