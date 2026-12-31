-- The Event calendar and who may see a school Event read each activity's kept Events (BP app docs/plans/fast-reads,
-- ticket 04; Jesse's yes 2026-12-30). Three functions worked out on every read whether an Event was a followed
-- activity's: the slow check, once for each likely pair (launch-ready 37 had cut it to those). They now look the pairs
-- up in private.activity_events through private.activity_events_of (20261230181525_feed_reads_kept_pairs.sql), which
-- 20261230172700_activity_events_kept.sql keeps right as Events and activities change. Who sees an Event, which
-- school games a reader keeps and every Event's points are the same for everyone
-- (tests/calendar_reads_kept_pairs.test.mjs).
--
-- Adds nothing but new bodies for three functions:
--
--   private.events_shown_to      who may see an Event. A middle school Event is for whoever follows its activity:
--                                `my_kept`, the kept Events of the caller's activities, read once and only when such
--                                an Event asks, in place of the check for each Event and each activity (two uses).
--   private.calendar_games_out   which school games the Event calendar leaves out. `my_kept` the same, each row with the
--                                team its activity plays as, since this read counts a game's two teams only and the
--                                kept pairs also count a meet's teams (two uses).
--   private.event_care           the Event calendar's points. `my_kept` by Event, joined as the Town feed joins it;
--                                `my_activities` and each Event's teams no longer put a name through sport_base (one
--                                use, and private.activity_may_have before it).
--   Launch-ready 37's pre-filter (the team guard before the check) is gone from the first and the third: the table
--   answers it. The second keeps a team test, on the kept rows, for the reason above.
--
-- Measured on the story database (PGlite, M4 Air, 2026-12-30), a Town of 4,000 Events (2,287 of them school games
-- below Big) and a reader who stars 25 activities of one school, the functions as they were and these side by side in
-- one database, the median of 15 rounds (BP app docs/plans/fast-reads/assets/04-before-after):
--   the signed-in calendar with its order   1,175.2 ms before (42.25 yardsticks), 120.4 ms after (4.24);
--                                           following nothing 693.2 ms (27.02) and 103.9 ms (4.01)
--   events_shown_to, the year               148.6 ms before, 59.4 ms after; following nothing 69.1 and 59.8
--   calendar_games_out, the year            899.8 ms before, 20.9 ms after; following nothing 820.8 and 29.4
--   event_care, 14 days                     30.7 ms before, 19.9 ms after; following nothing 19.1 and 19.9
-- A reader who follows nothing gains too: the old bodies read the caller's follows again for every game, and here that
-- cost more than the check did. Every row the same in the same place, both readers: the calendar 2,286 of 2,286 and
-- 2,051 of 2,051, who may see 2,916 of 2,916, the games left out 2,059 of 2,059, the points 474 of 474, a day's games
-- 19 of 19. The live database's times are fast-reads 09's.
--
-- Roll back: events_shown_to and event_care from 20261219030451_meets_every_school.sql, calendar_games_out from
-- 20261214033356_calendar_follower_reads_less.sql.

-- From 20261219030451_meets_every_school.sql, word for word but `my_kept` and the one line that asks it.
CREATE OR REPLACE FUNCTION private.events_shown_to(p_events uuid[], p_now timestamp with time zone DEFAULT now(), p_reach boolean DEFAULT true, p_dated boolean DEFAULT true)
 RETURNS SETOF uuid
 LANGUAGE plpgsql
 STABLE ROWS 100
 SET search_path TO ''
 SET plan_cache_mode TO 'force_generic_plan'
AS $function$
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
  ),
  -- The Events of the school activities the caller follows (fast-reads 04): each activity starred, and those of a
  -- whole school followed that play under another team's name (a co-op, another school's team). Which Events are an
  -- activity's is kept as Events and activities change (private.activity_events) and looked up here, once a read and
  -- only when a middle school Event asks.
  my_kept as materialized (
    select distinct k.event_id as id
    from private.activity_events_of(array(
      select a.id from public.town_follows f join public.team_activities a on a.id = f.target_id
      where f.follower_id = auth.uid() and f.target_type = 'activity'
      union all
      select a.id from public.town_follows f join public.teams t on t.uuid = f.target_id
      join public.team_activities a on a.team_id = t.id
      where f.follower_id = auth.uid() and f.target_type = 'team'
        and (a.fielded_by is not null or a.coop is not null))) k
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
                        and t.id = any((array_append(coalesce(e.team_ids, '{}'), e.activity_team) || coalesce(e.meet_teams, '{}'))))
           or e.id in (select k.id from my_kept k)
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
$function$;

-- From 20261214033356_calendar_follower_reads_less.sql, word for word but `my_activities`, `my_kept` and the one test that asks it.
create or replace function private.calendar_games_out(p_events uuid[])
returns setof uuid
language sql
stable
security invoker
set search_path = ''
as $$
  -- The school activities the caller follows, as events_shown_to counts them: each activity starred, and those of a
  -- whole school followed that play under another team's name.
  with my_activities as materialized (
    select a.id, coalesce(a.fielded_by, a.team_id) as fielder, a.coop
    from public.town_follows f join public.team_activities a on a.id = f.target_id
    where f.follower_id = auth.uid() and f.target_type = 'activity'
    union all
    select a.id, coalesce(a.fielded_by, a.team_id), a.coop
    from public.town_follows f join public.teams t on t.uuid = f.target_id
    join public.team_activities a on a.team_id = t.id
    where f.follower_id = auth.uid() and f.target_type = 'team'
      and (a.fielded_by is not null or a.coop is not null)
  ),
  -- Their kept Events (fast-reads 04; private.activity_events), read once, each with the team its activity plays as.
  my_kept as materialized (
    select k.event_id, m.fielder, m.coop
    from private.activity_events_of(array(select m.id from my_activities m)) k
    join my_activities m on m.id = k.activity_id
  )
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
    -- A game's own teams only, as before: the kept pairs also count a meet's teams (town-feed 95), which no game has,
    -- and one that had them would otherwise be kept by a follower it was never kept by.
    and not exists (select 1 from my_kept k
                    where k.event_id = e.id
                      and (k.fielder = any(array_append(coalesce(e.team_ids, '{}'), e.activity_team))
                           or k.coop = any(array_append(coalesce(e.team_ids, '{}'), e.activity_team))))
$$;

-- From 20261219030451_meets_every_school.sql, word for word but `my_kept`, and `my_activities` and the Event's
-- teams (`v`) without the names the check and its pre-filter read.
CREATE OR REPLACE FUNCTION private.event_care(p_events uuid[], p_now timestamp with time zone)
 RETURNS TABLE(event_id uuid, points double precision, fits boolean)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  with weights as (
    -- The Town feed's weights (supabase/town_feed.sql), the care parts only.
    select '{"interest":3,"friend":3,"follow":3,"importance":0.75,"notInterested":0.3,"town":1.5,"townMiles":4.5,"meeting":0.3,"noAbout":0.5,"noPlace":0.5,"aboutMin":30,"learned":2,"learnedFloor":0.8,"age":2}'::jsonb as w
  ),
  town as (
    -- Downtown St. Joseph, and the town's own teams a Sports pick follows: the Town feed's.
    select 45.5641::float8 as lat, -94.3183::float8 as lng,
           array['saint-benedict', 'saint-johns', 'kennedy', 'st-johns-prep']::text[] as own_teams
  ),
  me as (
    select coalesce(p.interests, '{}'::text[]) as interests
    from (select 1) one
    left join public.town_profiles p on p.user_id = auth.uid()
  ),
  hidden as materialized (
    select coalesce(e.club_id::text, e.source_name, e.submitted_by::text, '') as host, n.lowers
    from private.my_not_interested() n
    join public.club_events e on e.id = n.item_id
  ),
  my_activities as materialized (
    select (m.a).id as id, m.label, m.ord, coalesce((m.a).fielded_by, (m.a).team_id) as fielder, (m.a).coop as coop
    from (
      select a, t.short_name || ' ' || a.name as label, 1 as ord
      from public.town_follows f
      join public.team_activities a on a.id = f.target_id
      join public.teams t on t.id = a.team_id
      where f.follower_id = auth.uid() and f.target_type = 'activity'
      union all
      select a, t.short_name, 3
      from public.town_follows f
      join public.teams t on t.uuid = f.target_id
      join public.team_activities a on a.team_id = t.id
      where f.follower_id = auth.uid() and f.target_type = 'team'
        and (a.fielded_by is not null or a.coop is not null)) m
  ),
  -- Each Event of those activities, with the activities of the caller's it belongs to (fast-reads 04): the pairs are
  -- kept as Events and activities change (private.activity_events) and read here once, as the Town feed reads them.
  my_kept as materialized (
    select k.event_id, array_agg(k.activity_id) as activities
    from private.activity_events_of(array(select m.id from my_activities m)) k
    group by k.event_id
  ),
  my_schools as materialized (
    select t.id, t.short_name as label
    from public.town_follows f
    join public.teams t on t.uuid = f.target_id
    where f.follower_id = auth.uid() and f.target_type = 'team'
  ),
  cities as (
    select lower(pg.source_name) as source from public.town_pages pg where pg.slug = 'city'
  ),
  shown as (
    select e.*,
           (select array_agg(x order by x) from unnest(tg.tags) x where x = any(me.interests)) as matched,
           coalesce(e.club_id, case when e.submitted_by is null and e.source_name is not null
                                    then private.event_group(e.source_name, e.place_entry_id, e.title) end) as group_id,
           coalesce(e.club_id::text, e.source_name, e.submitted_by::text, '') as host,
           fl.followed as school_followed,
           mt.is_meeting,
           mt.board as meeting_board
    from public.club_events e
    cross join me
    cross join lateral (select t || case when e.interests_tagged_at is not null and kb.named
                                          and not t && array['middle_school', 'high_school', 'college']
                                     then array['middle_school'] else '{}' end as tags
                        from (select case when e.interests_tagged_at is not null then e.interests
                                          else array[e.category] end as t,
                                     concat_ws(' ', e.title, e.what, e.activity_name) ~* 'knowledge bowl' as named) kb) tg
    -- The caller's activities this Event belongs to; no row for most Events, and none at all for most callers.
    left join my_kept mk on mk.event_id = e.id
    cross join lateral (select (array_append(coalesce(e.team_ids, '{}'), e.activity_team) || coalesce(e.meet_teams, '{}')) as teams
                        offset 0) v
    cross join lateral (select case when e.team_ids is not null or e.activity_team is not null or e.meet_teams is not null then
      (select array[(array_agg(x.label order by x.ord, x.label))[1],
                    (array_agg(x.team order by x.ord, x.label) filter (where x.team = any(e.team_ids)))[1]]
       from (select m.label, m.ord,
                    case when m.coop = any(v.teams) then m.coop else m.fielder end as team
             from my_activities m
             where mk.activities is not null and m.id = any(mk.activities)
             union all
             select s.label, 2, s.id from my_schools s where s.id = any(v.teams)) x
      ) end as pick
                        offset 0) fp
    cross join lateral (select fp.pick[1] as followed) fl
    cross join lateral (select m.is_meeting, case when m.is_meeting then public.meeting_board(e) end as board
                        from (select coalesce(e.importance = 1, false)
                                     and exists (select 1 from cities c where c.source = lower(e.source_name))
                                     as is_meeting) m) mt
    where e.id = any(p_events)
  ),
  learned as materialized (
    select l.* from private.my_learned(p_now, p_events) l
  ),
  counted as (
    select s.*,
           coalesce(fg.friends, 0) as friends_n,
           sqrt(power((coalesce(s.lat, pt.lat) - town.lat) * 69, 2)
                + power((coalesce(s.lng, pt.lon) - town.lng) * 69 * cos(radians(town.lat)), 2)) as miles,
           coalesce(ln.up, 0) as learned_up, coalesce(ln.down, 0) as learned_down,
           coalesce(s.school_followed, fw.name) as followed,
           coalesce(gl.lean, 0) as gender_lean,
           coalesce(af.fit, 0) as age_fit
    from shown s
    cross join town
    left join learned ln on ln.item_id = s.id
    -- The follow it touches: the Town feed's own rule (private.followed_names, codebase-health-4 09).
    left join private.followed_names((select jsonb_agg(jsonb_build_object('id', x.id, 'board', x.meeting_board,
                                                                          'group', x.group_id))
                                      from shown x)) fw on fw.event_id = s.id
    left join private.friends_going(p_events) fg on fg.event_id = s.id
    left join private.gender_lean(p_events) gl on gl.event_id = s.id
    left join private.age_fit(p_events, p_now) af on af.event_id = s.id
    left join lateral (select pl.lat, pl.lon from public.places pl where pl.entry_id = s.place_entry_id limit 1) pt on true
  ),
  scored as (
    select c.id,
           (w->>'interest')::float8 * least(coalesce(array_length(c.matched, 1), 0), 1) as interest_pts,
           case when c.friends_n > 0 then (w->>'friend')::float8 else 0 end as friend_pts,
           (w->>'interest')::float8 * c.gender_lean as gender_pts,
           (w->>'age')::float8 * c.age_fit as age_pts,
           case when c.followed is not null
                     or (coalesce(c.importance, 3) <> 1
                         and 'watch_sports' = any(c.matched) and c.team_ids && (select t.own_teams from town t))
                then (w->>'follow')::float8 else 0 end as follow_pts,
           (w->>'learned')::float8 * c.learned_up as learned_pts,
           1 - (1 - (w->>'learnedFloor')::float8) * c.learned_down as learned_x,
           (w->>'importance')::float8 * (coalesce(c.importance, 3) - 1) as importance_pts,
           case when c.is_meeting then (w->>'meeting')::float8 else 1 end as meeting_x,
           case when c.team_ids is null and length(btrim(coalesce(c.description, ''))) < (w->>'aboutMin')::int
                then (w->>'noAbout')::float8 else 1 end
             * case when nullif(btrim(c.location), '') is null and c.place_entry_id is null
                    then (w->>'noPlace')::float8 else 1 end as facts_x,
           case when exists (select 1 from hidden h where h.lowers and h.host <> '' and h.host = c.host)
                then (w->>'notInterested')::float8 else 1 end as hidden_x,
           case when c.miles <= (w->>'townMiles')::float8 then (w->>'town')::float8 else 1 end as town_x
    from counted c, weights
  )
  select s.id,
         (1 + s.friend_pts + s.follow_pts + s.interest_pts + s.gender_pts + s.age_pts + s.importance_pts + s.learned_pts)
           * s.hidden_x * s.meeting_x * s.town_x * s.facts_x * s.learned_x,
         s.friend_pts + s.follow_pts + s.interest_pts + s.age_pts + s.learned_pts > 0
  from scored s
$function$;
