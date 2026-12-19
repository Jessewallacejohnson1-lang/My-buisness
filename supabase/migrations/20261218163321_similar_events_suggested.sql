-- Friend suggestions also offer adults who keep going to the same kinds of Events (BP app docs/plans/town-feed,
-- ticket 91). It takes back town-feed 15's "Never used: Going to the same events": a Going to an Event that is over
-- may now put someone on your list. The card still never says an Event, a Going, a day or a place, and nobody is told.
-- Same function as 20261215213623_test_accounts_out_of_search, every source and exclusion kept, plus one source.
--
-- A habit is one Interest whose Events a person went to 3 or more times in about the last half year. Two adults who
-- share a habit, each with Suggest me, Show my plans to friends and Show me to neighbors going on, are offered to
-- each other. similar_events is true when a habit is the card's only reason; no Interest, Event, count, day or place
-- leaves the database. Someone with one habit can still tell which Interest a card means: town-feed 91 says so by
-- name, and it is why faith and health Events count for nothing.
-- The return type changes, so the function is dropped and made again, and its grants given back.

-- 1. A Going is made when the database says. Jobs and migrations (the database's owner, the service key) keep theirs.
create function private.going_made_now()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if current_user in ('anon', 'authenticated') then
    new.created_at := now();
  end if;
  return new;
end;
$$;
create trigger event_rsvps_made_now before insert on public.event_rsvps
  for each row execute function private.going_made_now();

-- 2. The function.
drop function public.get_people_you_may_know();

create function public.get_people_you_may_know()
returns table (user_id uuid, display_name text, avatar_url text, since timestamptz, relation text,
               mutual_friends int, friends_since timestamptz, shared_group text, new_neighbor boolean,
               similar_events boolean)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
  adult boolean := not private.chat_minor(me);
  tester boolean := private.test_account(me);
  -- From when your own Going can make a habit: your 18th birthday. Null, and so no habits either way, for anyone
  -- under 18 or with no birthday, a Test account, or anyone with one of the three switches off.
  habits_from timestamptz := (
    select (p.birthday + interval '18 years') at time zone 'America/Chicago'
    from public.town_profiles p
    where p.user_id = me and adult and not tester
      and p.suggest_me and p.plans_to_friends and p.plans_to_neighbors);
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
    ), habit_events as materialized (
      -- An Event that counts, once for each of its Interests that can make a habit, and when it ended: approved, not
      -- called off, not a Group's or for friends only, over in the last 180 days. The far edge moves a week at a
      -- time, so nobody leaves a list on the day one Event turns 180 days old.
      select e.id, t.interest, ended.at as ended_at
      from public.club_events e
      cross join lateral (
        select case when e.interests_tagged_at is not null then e.interests else array[e.category] end as interests) own
      cross join lateral (select distinct u.interest from unnest(own.interests) as u(interest)) t
      cross join lateral (
        select coalesce(e.end_at, (e.event_date + 1)::timestamp at time zone 'America/Chicago') as at) ended
      where habits_from is not null
        and e.status = 'approved' and e.kind = 'event' and e.cancelled_at is null and e.club_id is null
        and not e.friends_only
        and ended.at <= now() and ended.at > date_trunc('week', now()) - interval '180 days'
        -- A faith or health Event counts for nothing, whatever else it is.
        and not (own.interests && array['faith', 'health'])
        -- The Interests that make a habit, named one by one: anything else, a new Interest included, makes none.
        -- Left out with faith and health: campus, college, high_school, middle_school and families_kids, which say
        -- who an Event is for.
        and t.interest = any (array['outdoors', 'lakes_biking', 'coffee', 'dining', 'bars', 'markets', 'live_music',
                                    'art_theater', 'crafts', 'talks', 'books', 'games', 'festivals', 'watch_sports',
                                    'play_sports', 'networking', 'town_meetings', 'volunteering'])
    ), my_habits as materialized (
      -- Yours first: a few rows by index, and only Events of those Interests are read for everyone else.
      -- "Went to" is a Going made before the Event ended (event_rsvps_made_now keeps that time honest), at 18 or over.
      select he.interest
      from public.event_rsvps r
      join habit_events he on he.id = r.event_id and r.created_at < he.ended_at
      where r.user_id = me and r.created_at >= habits_from
      group by he.interest
      having count(*) >= 3
    ), via_events as materialized (
      -- Everyone else who holds one of your habits, with their Going shown to neighbours. A Going made before their
      -- 18th birthday counts for nothing, so they are 18 or over today and a missing birthday drops out.
      -- Materialized: the checks on a person in `kept` run once for each person, never once for each Going.
      select distinct h.person
      from (select r.user_id as person
            from habit_events he
            join public.event_rsvps r on r.event_id = he.id and r.created_at < he.ended_at
            join public.town_profiles p on p.user_id = r.user_id and p.plans_to_friends and p.plans_to_neighbors
            where he.interest in (select m.interest from my_habits m)
              and r.user_id <> me
              and r.created_at >= (p.birthday + interval '18 years') at time zone 'America/Chicago'
            group by r.user_id, he.interest
            having count(*) >= 3) h
    ), candidates as materialized (
      select c.person, sum(c.mutual)::int as mutual, max(c.club) as club, bool_or(c.follows) as follows,
             max(c.joined) as joined, bool_and(c.joined is not null) as only_new,
             bool_or(c.shared) as shared
      from (select v.person, v.mutual, null::text as club, false as follows, null::timestamptz as joined,
                   false as shared
            from via_friends v
            union all
            select g.person, 0, g.club, false, null, false from via_groups g
            union all
            select fo.person, 0, null, true, null, false from followers fo
            union all
            select n.person, 0, null, false, n.joined, false from newcomers n
            union all
            select ev.person, 0, null, false, null, true from via_events ev) c
      group by c.person
    ), kept as (
      select c.person, c.mutual, c.club, c.only_new, c.shared,
             row_number() over (order by c.mutual desc, (c.club is not null) desc, c.follows desc,
                                         c.shared desc,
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
           k.only_new, k.shared and k.mutual = 0 and k.club is null
    from kept k
    cross join lateral private.neighbor_row(me, k.person) r
    order by k.n;
end;
$$;

revoke execute on function public.get_people_you_may_know() from public, anon;
grant execute on function public.get_people_you_may_know() to authenticated;
