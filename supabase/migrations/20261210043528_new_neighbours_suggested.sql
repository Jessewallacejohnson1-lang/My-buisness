-- People you may know also suggests new neighbours (BP app docs/plans/first-look, ticket 03; Jesse's yes
-- 2026-12-09). Same function as 20261031041419_suggestions_not_after_delete, every source and exclusion kept, plus
-- people who finished onboarding in the last 30 days, adult to adult only, newest first after the other three
-- sources. new_neighbor is true when that is the only reason, so the card can say "New in <town>". The return type
-- changes, so the function is dropped and made again, and its grants given back as 20261022150000 set them.

drop function public.get_people_you_may_know();

create function public.get_people_you_may_know()
returns table (user_id uuid, display_name text, avatar_url text, since timestamptz,
               relation text, mutual_friends int, friends_since timestamptz, shared_group text,
               new_neighbor boolean)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
  adult boolean := not private.chat_minor(me);
begin
  return query
    with mine as (
      select case when f.a = me then f.b else f.a end as friend
      from private.friendships f
      where me in (f.a, f.b)
    ), via_friends as (
      select case when f.a = m.friend then f.b else f.a end as person, count(*)::int as mutual
      from mine m
      join private.friendships f on m.friend in (f.a, f.b)
      where private.findable(m.friend)
      group by 1
    ), via_groups as (
      select theirs.user_id as person, min(c.name) as club
      from public.club_members mine_c
      join public.clubs c on c.id = mine_c.club_id and c.status = 'approved'
      join public.club_members theirs on theirs.club_id = mine_c.club_id
      where mine_c.user_id = me
      group by 1
    ), followers as (
      select t.follower_id as person
      from public.town_follows t
      where t.target_type = 'profile' and t.target_id = me
    ), newcomers as (
      -- New neighbours: onboarded in the last 30 days. Adult to adult only: a missing birthday counts as
      -- under 18, as private.chat_minor reads it. Nothing they did (a Going, a heart, a view) is a reason.
      select p.user_id as person, p.onboarded_at as joined
      from public.town_profiles p
      where adult
        and p.onboarded_at > now() - interval '30 days'
        and not private.chat_minor(p.user_id)
    ), candidates as (
      select c.person, sum(c.mutual)::int as mutual, max(c.club) as club, bool_or(c.follows) as follows,
             max(c.joined) as joined, bool_and(c.joined is not null) as only_new
      from (select v.person, v.mutual, null::text as club, false as follows, null::timestamptz as joined
            from via_friends v
            union all
            select g.person, 0, g.club, false, null from via_groups g
            union all
            select fo.person, 0, null, true, null from followers fo
            union all
            select n.person, 0, null, false, n.joined from newcomers n) c
      group by c.person
    ), kept as (
      select c.person, c.mutual, c.club, c.only_new,
             row_number() over (order by c.mutual desc, (c.club is not null) desc, c.follows desc,
                                         c.joined desc nulls last,
                                         lower(btrim(p.display_name)), c.person) as n
      from candidates c
      join public.town_profiles p on p.user_id = c.person and p.suggest_me
      where c.person <> me
        and private.findable(c.person)
        and private.relation(me, c.person) = 'none'
        and not exists (select 1 from private.suggestion_hides h
                        where h.user_id = me and h.hidden_id = c.person)
        and not exists (select 1 from private.friend_requests r
                        where r.from_id = c.person and r.to_id = me and r.cancelled_at is null)
      order by n
      limit 20
    )
    select r.user_id, r.display_name, r.avatar_url, r.since, r.relation, k.mutual, r.friends_since, k.club,
           k.only_new
    from kept k
    cross join lateral private.neighbor_row(me, k.person) r
    order by k.n;
end;
$$;

revoke execute on function public.get_people_you_may_know() from public, anon;
grant execute on function public.get_people_you_may_know() to authenticated;
