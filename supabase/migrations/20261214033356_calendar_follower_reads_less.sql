-- The Event calendar stays fast for a reader who follows many teams (BP app launch-ready 37). Which school games a
-- reader keeps (private.calendar_games_out) and which middle school Events they may see (private.events_shown_to) asked
-- public.activity_has_event about every followed activity for every game: a function call each, as it can't inline.
-- On live, a reader following 25 activities: 185 school games x 25 = 4,625 calls, about 1.1 s a calendar read. Now each
-- asks it only about an activity whose team (its own, its fielder's or its co-op's) the game names: the function's own
-- first rule, so no answer changes (tests/calendar_follower_reads_less.test.mjs). Live: the same match 1.1 s to 0.15 s.
-- The Town feed already asks this way (20261214020038_one_follow_lookup.sql, `real_events`). Nothing changes on screen.

-- 20261130040246_who_may_see_an_event.sql, word for word but the guard before activity_has_event.
create or replace function private.events_shown_to(p_events uuid[], p_now timestamptz default now(),
                                                   p_reach boolean default true, p_dated boolean default true)
returns setof uuid
-- plpgsql with a generic plan, so a session plans it once: planning the rules took longer than reading them.
language plpgsql
stable
security invoker
rows 100
set search_path = ''
set plan_cache_mode = force_generic_plan
as $$
begin
  return query
  with me as (
    -- Under 18 (ticket 19): from the caller's birthday; signed out or no birthday counts as grown.
    select coalesce(p.interests, '{}'::text[]) as interests,
           p.birthday is null or p.birthday <= (p_now at time zone 'America/Chicago')::date - interval '18 years'
             as adult
    from (select 1) one
    left join public.town_profiles p on p.user_id = auth.uid()
  ),
  -- Going or Hearted: every rule but the age ones lets these through (inside-cards 16).
  mine as materialized (
    select r.event_id as id from public.event_rsvps r where r.user_id = auth.uid() and r.event_id = any(p_events)
    union
    select l.event_id from public.event_likes l where l.user_id = auth.uid() and l.event_id = any(p_events)
  ),
  -- Each City's name on its Events: an importance 1 Event of one is a meeting (follows 03).
  cities as (
    select lower(pg.source_name) as source from public.town_pages pg where pg.slug = 'city'
  ),
  my_pages as (
    select lower(pg.source_name) as source
    from public.town_follows f
    join public.town_pages pg on pg.id = f.target_id
    where f.follower_id = auth.uid() and f.target_type = 'page'
  ),
  my_boards as (
    select b.id
    from public.town_follows f
    join public.city_boards b on b.id = f.target_id
    where f.follower_id = auth.uid() and f.target_type = 'board'
  )
  select e.id
  from unnest(p_events) i(id)
  join public.club_events e on e.id = i.id
  cross join me
  cross join lateral (select e.id in (select m.id from mine m) as mine,
                             case when e.interests_tagged_at is not null then e.interests else array[e.category] end as tags,
                             concat_ws(' ', e.title, e.what, e.activity_name) ~* 'knowledge bowl' as bowl) x
  -- Middle school sports and Knowledge Bowl (Jesse, 2026-11-05). A Knowledge Bowl is named in its title, what it is or
  -- its activity ("Quiz competition"), and one that isn't high school's or college's is middle school's, its tag or not:
  -- Kennedy's (K-8) had none (watch-every-place 50).
  cross join lateral (select case when e.interests_tagged_at is null then false else
                               (('middle_school' = any(x.tags) and ('watch_sports' = any(x.tags) or x.bowl))
                                or (x.bowl and not x.tags && array['middle_school', 'high_school', 'college'])) end
                             as young) y
  -- Nobody can sign up any more (watch-every-place 49).
  where (e.signups_closed_by is null or x.mine)
    -- Under 18 never sees what its place keeps to 18+ or 21+ (ticket 19), nor an age mark from 18 up: a host's Filter can
    -- say 19+ or Ages 18–30 (town-feed 52). Going or not.
    and (me.adult or not p_dated
         or not private.adults_only(e.place_entry_id, e.club_id, e.title || ' ' || coalesce(e.description, '')))
    and (me.adult or not p_dated or coalesce((regexp_match(e.ages, '^(?:Ages )?(\d+)(?:\+|–)'))[1]::int, 0) < 18)
    and (not p_reach or (
      -- For college students (onboarding 21): only for those who picked College.
      (not ('college' = any(e.interests) and e.interests_tagged_at is not null)
       or 'college' = any(me.interests) or x.mine)
      -- A City meeting: only for those who follow the City or its board, or picked Town meetings for one the tagger
      -- calls a meeting (town-feed 05, 27; onboarding 21).
      and (not (coalesce(e.importance = 1, false) and exists (select 1 from cities c where c.source = lower(e.source_name)))
           or ('town_meetings' = any(e.interests) and 'town_meetings' = any(me.interests))
           or exists (select 1 from my_pages p where p.source = lower(e.source_name))
           or exists (select 1 from my_boards b where b.id = public.meeting_board(e))
           or x.mine)
      -- Middle school: only for those who picked it, follow it (its school or activity, its place, page or Group, the
      -- neighbour who posted it), or have a friend Going. Asked only of the few that are, in this order: cheap first.
      and (not p_dated or not y.young or 'middle_school' = any(me.interests) or x.mine
           or exists (select 1 from private.friends_going(array[e.id]))
           or exists (select 1 from public.town_follows f join public.teams t on t.uuid = f.target_id
                      where f.follower_id = auth.uid() and f.target_type = 'team'
                        and t.id = any(array_append(coalesce(e.team_ids, '{}'), e.activity_team)))
           or exists (select 1 from public.town_follows f join public.team_activities a on a.id = f.target_id
                      where f.follower_id = auth.uid() and f.target_type = 'activity'
                        and case when coalesce(a.fielded_by, a.team_id) = any(array_append(coalesce(e.team_ids, '{}'), e.activity_team))
                                      or a.coop = any(array_append(coalesce(e.team_ids, '{}'), e.activity_team))
                                 then public.activity_has_event(a, e) end)
           or exists (select 1 from public.town_follows f join public.teams t on t.uuid = f.target_id
                      join public.team_activities a on a.team_id = t.id
                      where f.follower_id = auth.uid() and f.target_type = 'team'
                        and (a.fielded_by is not null or a.coop is not null)
                        and case when coalesce(a.fielded_by, a.team_id) = any(array_append(coalesce(e.team_ids, '{}'), e.activity_team))
                                      or a.coop = any(array_append(coalesce(e.team_ids, '{}'), e.activity_team))
                                 then public.activity_has_event(a, e) end)
           or (e.submitted_by is distinct from auth.uid() and (
                 (e.club_id is null and exists (select 1 from private.my_followed_people() p where p.id = e.submitted_by))
                 or exists (select 1 from public.town_follows f join public.places pl on pl.id = f.target_id
                            where f.follower_id = auth.uid() and f.target_type = 'place'
                              and (pl.entry_id = e.place_entry_id or pl.entry_id = any(e.collab_entry_ids)))
                 or exists (select 1 from my_pages p where p.source = lower(e.source_name))
                 or exists (select 1 from public.club_members m join public.clubs c on c.id = m.club_id
                            where m.user_id = auth.uid() and c.status = 'approved'
                              and c.id = coalesce(e.club_id, case when e.submitted_by is null and e.source_name is not null
                                                                  then private.event_group(e.source_name, e.place_entry_id, e.title) end))))))
    );
end
$$;

-- 20261208151536_calendar_school_games.sql, word for word but the guard before activity_has_event.
create or replace function private.calendar_games_out(p_events uuid[])
returns setof uuid
language sql
stable
security invoker
set search_path = ''
as $$
  select e.id
  from unnest(p_events) i(id)
  join public.club_events e on e.id = i.id
  -- A game is what draws the game card: two teams and a sport (the Town feed's test).
  where cardinality(e.team_ids) = 2 and e.sport is not null
    and e.interests_tagged_at is not null and e.interests && array['high_school', 'middle_school']
    and coalesce(e.importance, 0) < 4
    -- Its team, its activity or an activity its school fields, followed: events_shown_to's middle school follows.
    and not exists (select 1 from public.town_follows f join public.teams t on t.uuid = f.target_id
                    where f.follower_id = auth.uid() and f.target_type = 'team'
                      and t.id = any(array_append(e.team_ids, e.activity_team)))
    and not exists (select 1 from public.town_follows f join public.team_activities a on a.id = f.target_id
                    where f.follower_id = auth.uid() and f.target_type = 'activity'
                      and case when coalesce(a.fielded_by, a.team_id) = any(array_append(coalesce(e.team_ids, '{}'), e.activity_team))
                                    or a.coop = any(array_append(coalesce(e.team_ids, '{}'), e.activity_team))
                               then public.activity_has_event(a, e) end)
    and not exists (select 1 from public.town_follows f join public.teams t on t.uuid = f.target_id
                    join public.team_activities a on a.team_id = t.id
                    where f.follower_id = auth.uid() and f.target_type = 'team'
                      and (a.fielded_by is not null or a.coop is not null)
                      and case when coalesce(a.fielded_by, a.team_id) = any(array_append(coalesce(e.team_ids, '{}'), e.activity_team))
                                    or a.coop = any(array_append(coalesce(e.team_ids, '{}'), e.activity_team))
                               then public.activity_has_event(a, e) end)
$$;
