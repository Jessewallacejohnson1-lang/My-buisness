-- Test accounts out of neighbours' Search and People you may know (BP app docs/plans/launch-ready, ticket 39; Jesse,
-- 2026-12-15: "yes, and make the search fix"). Search showed "Avery Demo", the App Review demo account (launch-ready 12).
-- A Test account carries "test": true in its user_metadata (simulator sign-ups, proof_accounts.py, the demo pair).
-- Neither read checked it: private.findable checks anonymous, banned, named and blocks. Now a viewer without the mark
-- never sees a Test account there; a Test account still sees the others, so proof runs and the demo pair work as before.
-- private.findable itself is unchanged: chats, Groups and profiles that already know a Test account keep working.
-- Both functions are copied from the live database (as 20261207030056_full_name.sql and
-- 20261210043528_new_neighbours_suggested.sql made them), each with two lines added.

create or replace function private.test_account(p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select u.raw_user_meta_data -> 'test' = 'true'::jsonb from auth.users u where u.id = p_user), false)
$$;
revoke execute on function private.test_account(uuid) from public;

CREATE OR REPLACE FUNCTION public.search_neighbors(p_words text)
 RETURNS TABLE(user_id uuid, display_name text, avatar_url text, since timestamp with time zone, relation text, mutual_friends integer, friends_since timestamp with time zone)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  me uuid := private.need_real();
  -- The iPhone keyboard types a curly apostrophe: O’Brien finds O'Brien.
  words text := translate(lower(btrim(coalesce(p_words, ''))), '’', '''');
  tester boolean := private.test_account(me);
begin
  if words = '' then
    return;
  end if;
  return query
    -- The name first, then who may be found among those it matched: the check runs on a
    -- handful of names, not on every profile in the Town. The name shown, or the first and
    -- last name nobody sees (launch-ready 25).
    with named as (
      select p.user_id, translate(lower(btrim(p.display_name)), '’', '''') as folded,
             translate(lower(btrim(concat_ws(' ', p.first_name, p.last_name))), '’', '''') as full_name
      from public.town_profiles p
      where p.display_name is not null
    ), matched as materialized (
      select n.user_id, n.folded
      from named n
      where starts_with(n.folded, words)
         or exists (select 1 from regexp_split_to_table(n.folded, '\s+') w where starts_with(w, words))
         or (n.full_name <> '' and (starts_with(n.full_name, words)
             or exists (select 1 from regexp_split_to_table(n.full_name, '\s+') w where starts_with(w, words))))
    ), hits as (
      select m.user_id, m.folded
      from matched m
      where private.findable(m.user_id)
        and (tester or not private.test_account(m.user_id))
      order by starts_with(m.folded, words) desc, m.folded, m.user_id
      limit 20
    )
    select r.*
    from hits h
    cross join lateral private.neighbor_row(me, h.user_id) r
    order by starts_with(h.folded, words) desc, h.folded, h.user_id;
end;
$function$;

CREATE OR REPLACE FUNCTION public.get_people_you_may_know()
 RETURNS TABLE(user_id uuid, display_name text, avatar_url text, since timestamp with time zone, relation text, mutual_friends integer, friends_since timestamp with time zone, shared_group text, new_neighbor boolean)
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
  me uuid := private.need_real();
  adult boolean := not private.chat_minor(me);
  tester boolean := private.test_account(me);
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
        and (tester or not private.test_account(c.person))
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
$function$;
