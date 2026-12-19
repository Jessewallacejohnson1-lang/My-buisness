-- A meet is for every school in it (BP app town-feed 95; Jesse's yes, 2026-12-18): a school's league meet nearby showed
-- only to its host's followers (town-feed 93), though the league lists more of our schools in 5 of them: Tech competes
-- at CLC Dance Team and the Quad, and a Tech follower saw neither.
--
--   club_events.meet_teams   new: every school of ours in a meet, the host's too, as public.teams ids. Only the league
--                            reader writes it (read_events.games); a game keeps its two teams in team_ids. Not in
--                            team_ids, since anything with team_ids is a game to the finals reader, Game watch, live
--                            scores and the place facts' Games line.
--   Each match of an Event's teams to a follow takes meet_teams too: the Town feed (window_ids, real_events), who may
--   see it (events_shown_to), the Event calendar's points (event_care), the bell (get_my_changes), an activity's
--   Events (activity_has_event, activities_next_build), a school's page (school_feed, team_page). The Event calendar,
--   the Event of the day and town_page keep followers-only Events out, as before; calendar_games_out and get_day_games
--   are games only.
--   listed_for_writer, apply_judged   hand it over and write it (writer_wins: a read adds schools, never drops one).
--   The 5 meets live today with more than one of our schools get them here, from the league's lists read 2026-12-18;
--   the morning job writes the rest.
--
-- Roll back: the functions from their last migrations (activity_has_event 20261113173613, events_shown_to
-- 20261214033356, event_care 20261214020038, activities_next_build 20261209190201, school_feed 20261218225002,
-- team_page and listed_for_writer their newest, get_my_changes 20261119041615, apply_judged and the Town feed
-- 20261218045602 and before), then `alter table public.club_events drop column meet_teams`.

alter table public.club_events add column meet_teams text[];
comment on column public.club_events.meet_teams is
  'A meet''s schools of ours, the host''s too (public.teams ids): a follower of any sees it (BP app town-feed 95).';

CREATE OR REPLACE FUNCTION public.activity_has_event(a team_activities, e club_events)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select x.n is not null
    and (coalesce(a.fielded_by, a.team_id) = any((array_append(coalesce(e.team_ids, '{}'), e.activity_team) || coalesce(e.meet_teams, '{}')))
         or a.coop = any((array_append(coalesce(e.team_ids, '{}'), e.activity_team) || coalesce(e.meet_teams, '{}'))))
    and (private.sport_base(x.n) = private.sport_base(a.name)
         or (e.sport is null and private.sport_base(x.n) <> ''
             and ' ' || private.sport_base(a.name) || ' ' like '% ' || private.sport_base(x.n) || ' %'
             and not exists (select 1 from public.team_activities r
                             where r.team_id = a.team_id and private.sport_base(r.name) = private.sport_base(x.n)))
         or (e.sport is null and x.n like '%/%'
             and private.sport_base(a.name) in (select private.sport_base(p) from unnest(string_to_array(x.n, '/')) p)))
    and case
      when private.sport_gender(x.n) is not null
        then coalesce(private.sport_gender(a.name), private.sport_gender(x.n)) = private.sport_gender(x.n)
      else private.sport_gender(a.name) is not distinct from (
        select private.sport_gender(r.name) from public.team_activities r
        where r.team_id = coalesce(a.fielded_by, a.team_id) and r.fielded_by is null
          and private.sport_base(r.name) = private.sport_base(x.n)
        order by private.sport_gender(r.name) is not null,
                 lower(r.name) not like private.sport_base(x.n) || '%', r.sort
        limit 1)
    end
    and private.activity_may_have(private.sport_base(a.name), private.sport_gender(a.name), x.n,
                                  private.sport_base(x.n), private.sport_gender(x.n), e.sport is null)
  from (select coalesce(e.sport, e.activity_name) as n) x
$function$;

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
           or exists (select 1 from public.town_follows f join public.team_activities a on a.id = f.target_id
                      where f.follower_id = auth.uid() and f.target_type = 'activity'
                        and case when coalesce(a.fielded_by, a.team_id) = any((array_append(coalesce(e.team_ids, '{}'), e.activity_team) || coalesce(e.meet_teams, '{}')))
                                      or a.coop = any((array_append(coalesce(e.team_ids, '{}'), e.activity_team) || coalesce(e.meet_teams, '{}')))
                                 then public.activity_has_event(a, e) end)
           or exists (select 1 from public.town_follows f join public.teams t on t.uuid = f.target_id
                      join public.team_activities a on a.team_id = t.id
                      where f.follower_id = auth.uid() and f.target_type = 'team'
                        and (a.fielded_by is not null or a.coop is not null)
                        and case when coalesce(a.fielded_by, a.team_id) = any((array_append(coalesce(e.team_ids, '{}'), e.activity_team) || coalesce(e.meet_teams, '{}')))
                                      or a.coop = any((array_append(coalesce(e.team_ids, '{}'), e.activity_team) || coalesce(e.meet_teams, '{}')))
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
$function$;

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
    select m.a, m.label, m.ord, coalesce((m.a).fielded_by, (m.a).team_id) as fielder, (m.a).coop as coop,
           private.sport_base((m.a).name) as base, private.sport_gender((m.a).name) as gender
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
    cross join lateral (select x.n, (array_append(coalesce(e.team_ids, '{}'), e.activity_team) || coalesce(e.meet_teams, '{}')) as teams,
                               case when f.follows then private.sport_base(x.n) end as base,
                               case when f.follows then private.sport_gender(x.n) end as gender
                        from (select coalesce(e.sport, e.activity_name) as n) x,
                             (select exists (select 1 from my_activities) as follows) f
                        offset 0) v
    cross join lateral (select case when e.team_ids is not null or e.activity_team is not null or e.meet_teams is not null then
      (select array[(array_agg(x.label order by x.ord, x.label))[1],
                    (array_agg(x.team order by x.ord, x.label) filter (where x.team = any(e.team_ids)))[1]]
       from (select m.label, m.ord,
                    case when m.coop = any(v.teams) then m.coop else m.fielder end as team
             from my_activities m
             where case when (m.fielder = any(v.teams) or m.coop = any(v.teams))
                         and private.activity_may_have(m.base, m.gender, v.n, v.base, v.gender, e.sport is null)
                        then public.activity_has_event(m.a, e) end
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

CREATE OR REPLACE FUNCTION private.activities_next_build(p_teams text[])
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with acts as materialized (
    select a, a.id, coalesce(a.fielded_by, a.team_id) as fielder, a.coop,
           private.sport_base(a.name) as base, private.sport_gender(a.name) as gender
    from public.team_activities a
    join public.teams t on t.id = a.team_id and t.local
    where a.team_id = any(p_teams)),
  evs as materialized (
    select e, k.team, x.n, private.sport_base(x.n) as base, private.sport_gender(x.n) as gender
    from public.club_events e,
         lateral (select coalesce(e.sport, e.activity_name) as n) x,
         lateral (select distinct unnest((array_append(coalesce(e.team_ids, '{}'), e.activity_team) || coalesce(e.meet_teams, '{}'))) as team) k
    where e.status = 'approved' and e.cancelled_at is null
      and e.event_date >= (now() at time zone 'America/Chicago')::date
      and k.team in (select fielder from acts union select coop from acts)),
  pairs as materialized (
    select a.id, a.a, v.e, (v.e).event_date, (v.e).start_time
    from acts a cross join lateral unnest(array[a.fielder, a.coop]) f(team) join evs v on v.team = f.team
    where private.activity_may_have(a.base, a.gender, v.n, v.base, v.gender, (v.e).sport is null))
  select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'date', n.event_date, 'time', n.start_time)), '[]'::jsonb)
  from (select distinct on (id) id, a from pairs order by id) a
  -- An activity's pairs varsity first (team-pages 05), then soonest first, asked in turn until one is its: the inner order and `offset 0` keep the
  -- planner from asking every pair before sorting.
  cross join lateral (
    select c.event_date, c.start_time
    from (select p.e, p.event_date, p.start_time from pairs p where p.id = a.id
          order by private.below_varsity((p.e).sport), p.event_date, p.start_time offset 0) c
    where public.activity_has_event(a.a, c.e)
    order by private.below_varsity((c.e).sport), c.event_date, c.start_time
    limit 1) n
$function$;

CREATE OR REPLACE FUNCTION public.school_feed(p_team uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with today as (select (now() at time zone 'America/Chicago')::date as d),
  t as (select * from public.teams where uuid = p_team and local),
  acts as materialized (
    select a, a.id, a.sort, coalesce(a.fielded_by, a.team_id) as fielder, a.coop,
           private.sport_base(a.name) as base, private.sport_gender(a.name) as gender
    from t join public.team_activities a on a.team_id = t.id),
  -- team_page's own pick, from 30 days back.
  evs as materialized (
    select e, k.team, x.n, private.sport_base(x.n) as base, private.sport_gender(x.n) as gender
    from public.club_events e,
         lateral (select coalesce(e.sport, e.activity_name) as n) x,
         lateral (select distinct unnest((array_append(coalesce(e.team_ids, '{}'), e.activity_team) || coalesce(e.meet_teams, '{}'))) as team) k
    where e.status = 'approved' and e.cancelled_at is null
      and e.event_date >= (select d from today) - 30
      and k.team in (select fielder from acts union select coop from acts)),
  pairs as materialized (
    select a.id as activity, a.sort, a.a, v.e
    from acts a cross join lateral unnest(array[a.fielder, a.coop]) f(team) join evs v on v.team = f.team
    where private.activity_may_have(a.base, a.gender, v.n, v.base, v.gender, (v.e).sport is null)),
  -- Each Event once, with its first activity in the page's order.
  hits as materialized (
    select distinct on ((p.e).id) (p.e).id, p.activity, (p.e).event_date as day,
           private.start_minutes((p.e).start_time) as mins,
           (p.e).final_score is not null and (p.e).event_date = (select d from today) - 1 as last_final
    from pairs p
    where public.activity_has_event(p.a, p.e)
    order by (p.e).id, p.sort),
  cards as (
    select h.*, ec.card || jsonb_build_object('activity', h.activity) as card
    from hits h join private.event_cards(array(select id from hits)) ec on ec.id = h.id)
  select jsonb_build_object(
    'coming', coalesce((select jsonb_agg(c.card order by not c.last_final, c.day, c.mins nulls first, c.id)
                        from cards c where c.day >= (select d from today) or c.last_final), '[]'::jsonb),
    'past', coalesce((select jsonb_agg(c.card order by c.day desc, c.mins desc nulls last, c.id)
                      from cards c where c.day < (select d from today) and not c.last_final), '[]'::jsonb))
  from t
$function$;

CREATE OR REPLACE FUNCTION public.team_page(p_team uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with t as (select * from public.teams where uuid = p_team and local),
  acts as materialized (
    select a, a.id, a.sort, coalesce(a.fielded_by, a.team_id) as fielder, a.coop,
           private.sport_base(a.name) as base, private.sport_gender(a.name) as gender
    from t join public.team_activities a on a.team_id = t.id),
  -- Each event once a team it names, so it meets each activity by its team with an equal join.
  evs as materialized (
    select e, k.team, x.n, private.sport_base(x.n) as base, private.sport_gender(x.n) as gender
    from public.club_events e,
         lateral (select coalesce(e.sport, e.activity_name) as n) x,
         lateral (select distinct unnest((array_append(coalesce(e.team_ids, '{}'), e.activity_team) || coalesce(e.meet_teams, '{}'))) as team) k
    where e.status = 'approved' and e.cancelled_at is null
      and e.event_date >= (now() at time zone 'America/Chicago')::date - 1
      and k.team in (select fielder from acts union select coop from acts)),
  -- Materialized so activity_has_event sees only these: left to the planner, it ran first, being the cheaper call.
  pairs as materialized (
    select a.id as activity, a.sort, a.a, v.e
    from acts a cross join lateral unnest(array[a.fielder, a.coop]) f(team) join evs v on v.team = f.team
    where private.activity_may_have(a.base, a.gender, v.n, v.base, v.gender, (v.e).sport is null)),
  hits as materialized (
    select p.activity, p.sort, (p.e).id, (p.e).title, (p.e).event_date, (p.e).start_time, (p.e).location,
           (p.e).sport
    from pairs p
    where public.activity_has_event(p.a, p.e))
  select jsonb_build_object(
    'id', t.uuid, 'name', coalesce(t.school_name, t.name), 'short', t.short_name, 'logo', t.logo_url,
    'colors', t.colors,
    'games', coalesce((
      select jsonb_agg(g order by g ->> 'date', g ->> 'time')
      from (
        select jsonb_build_object('id', e.id, 'sport', e.sport, 'date', e.event_date,
                                  'time', e.start_time, 'location', e.location,
                                  'other', coalesce(o.short_name, o.name,
                                                    e.team_ids[case when e.team_ids[1] = t.id then 2 else 1 end])) as g
        from public.club_events e
        left join public.teams o on o.id = e.team_ids[case when e.team_ids[1] = t.id then 2 else 1 end]
        where t.id = any(e.team_ids) and e.status = 'approved' and e.cancelled_at is null
          and not e.followers_only
          and e.event_date >= (now() at time zone 'America/Chicago')::date
        order by e.event_date, e.start_time
        limit 5
      ) x), '[]'::jsonb),
    'activities', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', a.id, 'name', (a.a).name, 'note', (a.a).note, 'kind', (a.a).kind, 'meets', (a.a).meets,
        'following', exists (select 1 from public.town_follows f where f.follower_id = auth.uid()
                             and f.target_type = 'activity' and f.target_id = a.id),
        'next', (select jsonb_build_object('id', h.id, 'title', h.title, 'date', h.event_date, 'time', h.start_time)
                 from hits h
                 where h.activity = a.id and h.event_date >= (now() at time zone 'America/Chicago')::date
                 -- Its next varsity game; a JV or lower one only when none is ahead (team-pages 05).
                 order by private.below_varsity(h.sport), h.event_date, h.start_time
                 limit 1)) order by a.sort)
      from acts a), '[]'::jsonb),
    'events', coalesce((
      select jsonb_agg(jsonb_build_object('id', h.id, 'title', h.title, 'date', h.event_date, 'time', h.start_time,
                                          'location', h.location, 'activity', h.activity)
                       order by h.event_date, h.start_time, h.sort)
      from (select distinct on (id) * from hits order by id, sort) h), '[]'::jsonb))
  from t
$function$;

CREATE OR REPLACE FUNCTION public.get_my_changes(p_now timestamp with time zone DEFAULT now())
 RETURNS TABLE(card jsonb, changed_at timestamp with time zone, moved_from jsonb, followed text, followed_logo text)
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  with town as (
    select (p_now at time zone 'America/Chicago')::date as today
  ),
  -- What the caller follows of the schools: get_town_feed's my_activities and my_schools. Each activity starred
  -- (`ord` 1), then the activities of a whole school followed that play under another team's name (3), named by the
  -- school as a whole school's are (2). `fielder` and `coop`: the teams it plays as.
  my_activities as (
    select m.a, m.label, m.logo, m.ord, coalesce((m.a).fielded_by, (m.a).team_id) as fielder, (m.a).coop as coop
    from (
      select a, t.short_name || ' ' || a.name as label, t.logo_url as logo, 1 as ord
      from public.town_follows f
      join public.team_activities a on a.id = f.target_id
      join public.teams t on t.id = a.team_id
      where f.follower_id = auth.uid() and f.target_type = 'activity'
      union all
      select a, t.short_name, t.logo_url, 3
      from public.town_follows f
      join public.teams t on t.uuid = f.target_id
      join public.team_activities a on a.team_id = t.id
      where f.follower_id = auth.uid() and f.target_type = 'team'
        and (a.fielded_by is not null or a.coop is not null)) m
  ),
  my_schools as (
    select t.id, t.short_name as label, t.logo_url as logo
    from public.town_follows f
    join public.teams t on t.uuid = f.target_id
    where f.follower_id = auth.uid() and f.target_type = 'team'
  ),
  -- Each whole row as `ev`, since activity_has_event takes a club_events row.
  changed as (
    select e as ev, coalesce(e.cancelled_at, e.moved_at) as changed_at,
           exists (select 1 from public.event_rsvps r where r.event_id = e.id and r.user_id = auth.uid()) as going,
           -- Hearted (inside-cards 16): told when it's called off, never when it moves.
           exists (select 1 from public.event_likes l where l.event_id = e.id and l.user_id = auth.uid()) as hearted
    from public.club_events e cross join town
    where auth.uid() is not null
      and e.status = 'approved'
      and e.kind = 'event'
      and e.event_date >= town.today
      and coalesce(e.cancelled_at, e.moved_at) is not null
  ),
  told as (
    select (c.ev).*, c.changed_at, c.going, fl.label, fl.logo, fl.side
    from changed c
    -- The activity or school followed that this Event is of: an activity starred first, then the whole school,
    -- then a school whose activity plays in it under another team's name; a school named with the Event's sport or
    -- activity ("Apollo Football"). `side`: the first pick that is a side of the game, the co-op's team when the
    -- co-op plays, else its own (the Town feed's game.mine, daily-tab 27).
    left join lateral (
      select (array_agg(x.label order by x.ord, x.label))[1] as label,
             (array_agg(x.logo order by x.ord, x.label))[1] as logo,
             (array_agg(x.team order by x.ord, x.label) filter (where x.team = any((c.ev).team_ids)))[1] as side
      from (
        select m.label || case when m.ord = 3 then coalesce(' ' || coalesce((c.ev).sport, (c.ev).activity_name), '')
                               else '' end as label,
               m.logo, m.ord,
               case when m.coop = any((array_append(coalesce((c.ev).team_ids, '{}'), (c.ev).activity_team) || coalesce((c.ev).meet_teams, '{}')))
                    then m.coop else m.fielder end as team
        from my_activities m
        where ((c.ev).team_ids is not null or (c.ev).activity_team is not null or (c.ev).meet_teams is not null) and public.activity_has_event(m.a, c.ev)
        union all
        select s.label || coalesce(' ' || coalesce((c.ev).sport, (c.ev).activity_name), ''), s.logo, 2, s.id
        from my_schools s
        where s.id = any((c.ev).team_ids) or s.id = (c.ev).activity_team or s.id = any((c.ev).meet_teams)) x
      ) fl on true
    where c.going or (c.hearted and (c.ev).cancelled_at is not null)
       or (fl.label is not null and c.changed_at > p_now - interval '7 days')
  )
  -- The Event card, asked once for all of the rows: its game carries the score, and your side as game.mine.
  select coalesce(case when t.side is not null and jsonb_typeof(ec.card->'game') = 'object'
                       then jsonb_set(ec.card, '{game,mine}',
                                      (select to_jsonb(tm.uuid) from public.teams tm where tm.id = t.side)) end,
                  ec.card),
         t.changed_at, case when t.cancelled_at is null then t.moved_from end, t.label, t.logo
  from told t
  join private.event_cards(array(select x.id from told x)) ec on ec.id = t.id
  order by t.changed_at desc, t.id
$function$;

CREATE OR REPLACE FUNCTION public.listed_for_writer()
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select coalesce(jsonb_agg(to_jsonb(x)), '[]'::jsonb)
  from (
    select e.id, e.status, e.title, e.event_date, e.start_time, e.end_at, e.all_day, e.location,
           e.source_name, e.source_uid, e.source_url, e.price, e.category, e.shows_from, e.review_reason, e.cancelled_at,
           e.signups_closed_by, e.place_entry_id, e.description, e.about_written_at, e.source_words, e.photo_checked_at,
           e.ages, e.signup_by, e.for_gender, e.collab_entry_ids, e.followers_only, e.activity_team, e.activity_name,
           e.sport, e.team_ids, e.meet_teams, e.occasion,
           coalesce((select jsonb_object_agg(w.k, w.v) from (
             select distinct on (f.k) f.k, f.v
             from public.feed_judgments j cross join lateral jsonb_each(j.was) as f(k, v)
             where j.event_id = e.id and j.outcome = 'fixed' order by f.k, j.judged_at) w), '{}'::jsonb) as judge_was,
           e.club_id is null and e.submitted_by is null as found,
           coalesce((select jsonb_agg(jsonb_build_object('source_name', m.source_name,
             'source_url', m.source_url, 'source_uid', m.source_uid, 'trust', m.trust, 'sure', m.sure))
             from public.event_mentions m where m.event_id = e.id), '[]'::jsonb) as mentions
    from public.club_events e
    where e.kind = 'event' and (e.event_date >= (now() at time zone 'America/Chicago')::date - 1
      or (e.end_at at time zone 'America/Chicago')::date >= (now() at time zone 'America/Chicago')::date)
      and (e.club_id is null
           or exists (select 1 from public.clubs c where c.id = e.club_id and c.status = 'approved' and not c.private))
  ) x;
$function$;

-- The 5 meets with more than one of our schools on the league's lists: CLC Dance Team, the Quad, Sartell's tournament,
-- Royalton's triangular and the Granite City Showcase's three days. Apollo's Dec 29 basketball tournament stays Apollo's:
-- the other schools list only their own games there, each its own game card. No trigger on club_events watches this
-- column.
update public.club_events e set meet_teams = v.teams
from (values
  ('e72954f0-1903-4d9b-b4e2-e898d1f25750'::uuid, array['apollo', 'rocori', 'sartell', 'sauk-rapids-rice', 'tech']),
  ('a1d3607e-b133-4ecf-b8b9-6e2ac6728b60'::uuid, array['apollo', 'cathedral', 'eden-valley-watkins', 'tech']),
  ('ed8659d2-6fb8-4711-9fcf-cdb858c19bdd'::uuid, array['sartell', 'sauk-rapids-rice']),
  ('9514df2c-5123-44b6-ae16-5434bceb678c'::uuid, array['eden-valley-watkins', 'royalton']),
  ('271679ea-1a6d-49ba-b5fa-d068deaaa579'::uuid, array['cathedral', 'sauk-rapids-rice']),
  ('445c7964-e3fa-4007-a6c8-74b0d55d5fa5'::uuid, array['cathedral', 'sauk-rapids-rice']),
  ('65405160-aef1-4df8-91f9-c8998e19faca'::uuid, array['cathedral', 'sauk-rapids-rice'])) as v(id, teams)
where e.id = v.id;

-- apply_judged: meet_teams in the Events it takes, written as given. The copy of supabase/apply_judged.sql below.
create or replace function public.apply_judged(p_events jsonb, p_mentions jsonb, p_upgrades jsonb, p_news jsonb,
                                    p_cancelled jsonb default '[]', p_restored jsonb default '[]')
returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  n_events int; n_mentions int; n_upgrades int; n_news int; n_cancelled int; n_restored int;
  events_added jsonb; news_added jsonb;
begin
  -- The plan that decides (sources/scripts/writer_wins.py) marks each Event it sends "plan": 2. A morning script from
  -- before it sent a listed Event whole, for this step to judge; written as given, that would undo every rule above, so
  -- a call with one such Event is refused whole. Either go-live order is safe, and so is rolling back the scripts alone.
  if exists (select 1 from jsonb_array_elements(p_events) as x(item) where x.item->>'plan' is distinct from '2') then
    raise exception 'apply_judged: an Event without "plan": 2 comes from a morning script before codebase-health-3 04; nothing written';
  end if;

  -- 0. Every team a game names (game-card 01), so its card has both before a logo is found.
  insert into public.teams (id, name, short_name)
  select distinct t.id, t.name, coalesce(t.short, t.name)
  from jsonb_to_recordset(p_events) as x(team_ids text[], team_names text[], team_shorts text[])
  cross join lateral unnest(x.team_ids, x.team_names, x.team_shorts) as t(id, name, short)
  where t.id is not null and t.name is not null
  on conflict (id) do nothing;

  -- 1. Events as the plan sent them (write_judged.payloads; writer_wins decides which writer wins on each fact). One
  --    already listed under its key takes each column the plan sent, as given, and keeps every column it left out; a
  --    new one is added whole. Under a key that came meanwhile, the row is left as it is: the plan never saw it.
  --    Added are the ones inserted.
  with given as (
    select a.n, a.item, x.*
    from jsonb_array_elements(p_events) with ordinality as a(item, n)
    cross join lateral jsonb_to_record(a.item) as x(status text, title text, event_date date,
      start_time text, end_at timestamptz, all_day boolean, location text, description text,
      source_name text, source_url text, source_uid text, category text, shows_from date,
      place_entry_id text, sport text, team_ids text[], meet_teams text[], occasion text,
      followers_only boolean, activity_team text, activity_name text, price text, ages text, signup_by date, gender text, for_gender text,
      collab_entry_ids text[], source_words text, about_written_at timestamptz, photo_checked_at timestamptz)
  ), listed as (
    select g.*, e.id as event_id
    from given g join public.club_events e on e.source_name = g.source_name and e.source_uid = g.source_uid
  ), changed as (
    update public.club_events e set
      -- The status the plan sent, against the row as it is now (as p_upgrades does): an admin's call made since the
      -- plan read it stands. Only pending -> approved, and a misread's decline back to pending.
      status = case when not l.item ? 'status' then e.status
        when l.status = 'approved' and e.status = 'pending' and e.review_reason is null then 'approved'
        when l.status = 'pending' and e.status = 'rejected' and e.review_reason is not null
          and e.review_reason <> 'not_event' then 'pending'
        else e.status end,
      title = case when l.item ? 'title' then l.title else e.title end,
      event_date = case when l.item ? 'event_date' then l.event_date else e.event_date end,
      start_time = case when l.item ? 'start_time' then l.start_time else e.start_time end,
      end_at = case when l.item ? 'end_at' then l.end_at else e.end_at end,
      all_day = case when l.item ? 'all_day' then l.all_day else e.all_day end,
      location = case when l.item ? 'location' then l.location else e.location end,
      place_entry_id = case when l.item ? 'place_entry_id' then l.place_entry_id else e.place_entry_id end,
      description = case when l.item ? 'description' then l.description else e.description end,
      about_written_at = case when l.item ? 'about_written_at' then l.about_written_at else e.about_written_at end,
      source_words = case when l.item ? 'source_words' then l.source_words else e.source_words end,
      photo_checked_at = case when l.item ? 'photo_checked_at' then l.photo_checked_at else e.photo_checked_at end,
      source_url = case when l.item ? 'source_url' then l.source_url else e.source_url end,
      price = case when l.item ? 'price' then l.price else e.price end,
      ages = case when l.item ? 'ages' then l.ages else e.ages end,
      signup_by = case when l.item ? 'signup_by' then l.signup_by else e.signup_by end,
      for_gender = case when l.item ? 'for_gender' then l.for_gender else e.for_gender end,
      collab_entry_ids = case when l.item ? 'collab_entry_ids' then l.collab_entry_ids else e.collab_entry_ids end,
      category = case when l.item ? 'category' then l.category else e.category end,
      shows_from = case when l.item ? 'shows_from' then l.shows_from else e.shows_from end,
      sport = case when l.item ? 'sport' then l.sport else e.sport end,
      team_ids = case when l.item ? 'team_ids' then l.team_ids else e.team_ids end,
      meet_teams = case when l.item ? 'meet_teams' then l.meet_teams else e.meet_teams end,
      occasion = case when l.item ? 'occasion' then l.occasion else e.occasion end,
      followers_only = case when l.item ? 'followers_only' then l.followers_only else e.followers_only end,
      activity_team = case when l.item ? 'activity_team' then l.activity_team else e.activity_team end,
      activity_name = case when l.item ? 'activity_name' then l.activity_name else e.activity_name end
    from listed l
    where e.id = l.event_id
    returning 1
  ), added as (
    insert into public.club_events (status, kind, title, event_date, start_time, end_at, all_day,
      location, description, source_name, source_url, source_uid, category, shows_from, place_entry_id,
      sport, team_ids, meet_teams, occasion, followers_only, activity_team, activity_name, price, ages, for_gender, collab_entry_ids,
      source_words, signup_by)
    select x.status, 'event', x.title, x.event_date, x.start_time, x.end_at, x.all_day, x.location,
      x.description, x.source_name, x.source_url, x.source_uid, x.category, x.shows_from, x.place_entry_id,
      x.sport, x.team_ids, x.meet_teams, x.occasion, coalesce(x.followers_only, false), x.activity_team, x.activity_name,
      nullif(x.price, ''), nullif(x.ages, ''), nullif(x.gender, ''), coalesce(x.collab_entry_ids, '{}'),
      nullif(x.source_words, ''), x.signup_by
    from given as x
    where not exists (select 1 from listed l where l.n = x.n)
    on conflict on constraint club_events_source_uid_key do nothing
    returning source_name, source_uid
  )
  select (select count(*) from changed) + (select count(*) from added),
    coalesce((select jsonb_agg(g.n - 1 order by g.n) from given g
              where exists (select 1 from added a where a.source_name = g.source_name and a.source_uid = g.source_uid)), '[]')
  into n_events, events_added;

  -- 2. Every mention (ADR-021), counted toward the two-mention rule next time.
  insert into public.event_mentions (event_id, source_name, source_url, source_uid, trust, sure)
  select e.id, x.source_name, x.source_url, x.source_uid, x.trust, x.sure
  from jsonb_to_recordset(p_mentions) as x(event_id uuid, event_source_name text,
    event_source_uid text, source_name text, source_url text, source_uid text, trust text, sure boolean)
  join public.club_events e on e.id = x.event_id
    or (x.event_id is null and e.source_name = x.event_source_name and e.source_uid = x.event_source_uid)
  on conflict (event_id, source_name, source_url) do update set source_uid = excluded.source_uid,
    trust = excluded.trust, sure = excluded.sure, last_seen = now();
  get diagnostics n_mentions = row_count;

  -- 3. Listed events a new mention publishes: pending -> approved, never an admin's call.
  update public.club_events e set status = 'approved'
  from jsonb_array_elements_text(p_upgrades) as x(id)
  where e.id = x.id::uuid and e.status = 'pending' and e.review_reason is null
    and e.club_id is null and e.submitted_by is null;
  get diagnostics n_upgrades = row_count;

  -- 4. News for the town board's store, with its publish time, its interests and the place that
  --    posted it (town-feed 35). The plan left repeats out (write_judged.repeat_of); each is added, or
  --    re-read into the one already there under the same title.
  with given as (
    select a.n, x.*
    from jsonb_array_elements(p_news) with ordinality as a(item, n)
    cross join lateral jsonb_to_record(a.item) as x(title text, blurb text, category text, source_name text,
      source_url text, tier numeric, status text, starts_at timestamptz, ends_on date, shows_from timestamptz, interests text[], place_entry_id text)
  ), judged as (
    select g.*,
      exists (select 1 from public.board_items b where lower(b.title) = lower(g.title) and b.source_name = g.source_name
              and coalesce(b.starts_at, '-infinity'::timestamptz) = coalesce(g.starts_at, '-infinity'::timestamptz)) as listed
    from given g
  ), written as (
    insert into public.board_items (title, blurb, category, source_name, source_url, tier, status,
      starts_at, ends_on, published_at, fetched_at, interests, place_entry_id)
    select x.title, x.blurb, x.category, x.source_name, x.source_url, x.tier, x.status, x.starts_at, x.ends_on,
      case when x.status = 'published' then greatest(now(), x.shows_from) end, now(), x.interests, x.place_entry_id
    from judged as x
    on conflict (lower(title), source_name, coalesce(starts_at, '-infinity'::timestamptz)) do update set
      blurb = excluded.blurb, source_url = excluded.source_url, fetched_at = now(),
      ends_on = coalesce(excluded.ends_on, board_items.ends_on),
      -- The first read's interests stand, as an Event's category does; a writer from before them
      -- (the cloud routine until this is pushed) leaves both as they were.
      interests = coalesce(board_items.interests, excluded.interests),
      place_entry_id = coalesce(excluded.place_entry_id, board_items.place_entry_id),
      status = case when board_items.status = 'staging' and excluded.status = 'published'
        then 'published' else board_items.status end,
      published_at = case when board_items.status = 'staging' and excluded.status = 'published'
        then excluded.published_at else board_items.published_at end
    returning 1
  )
  select (select count(*) from written),
    coalesce(jsonb_agg(n - 1 order by n) filter (where not listed), '[]')
  into n_news, news_added
  from judged;

  -- 5. Found events their schedule dropped: kept and marked cancelled, never deleted; the app
  --    shows the Canceled tag (Jesse, 2026-10-15), so the title stays as written.
  update public.club_events e set cancelled_at = now()
  from jsonb_array_elements_text(p_cancelled) as x(id)
  where e.id = x.id::uuid and e.cancelled_at is null and e.club_id is null and e.submitted_by is null;
  get diagnostics n_cancelled = row_count;

  -- 6. Cancelled events back on their schedule: a re-read by its own source or a mention under another's (the plan
  --    lists both).
  update public.club_events e set cancelled_at = null
  from jsonb_array_elements_text(p_restored) as x(id)
  where e.id = x.id::uuid and e.cancelled_at is not null;
  get diagnostics n_restored = row_count;

  return jsonb_build_object('events', n_events, 'mentions', n_mentions,
                            'published_by_mention', n_upgrades, 'news', n_news,
                            'cancelled', n_cancelled, 'restored', n_restored,
                            'added', jsonb_build_object('events', events_added, 'news', news_added));
end;
$$;

revoke all on function public.apply_judged(jsonb, jsonb, jsonb, jsonb, jsonb, jsonb) from public, anon, authenticated;
grant execute on function public.apply_judged(jsonb, jsonb, jsonb, jsonb, jsonb, jsonb) to service_role;

-- The Town feed: meet_teams in window_ids and real_events' teams. The copy of supabase/town_feed.sql below.
-- The same creator never twice in a row (BP app town-feed 66, Jesse 2026-11-13). Takes the Town feed's cards in their
-- order, each as its creator (a number per creator) and its lane (0 live and the top five on top, 1 Events and posts, 2 News, 3 a must-know), and gives
-- back the order to show them in, as places in that list. Every spot keeps its lane, so live stays on top and News keeps
-- its spots. Each spot takes the first card of its lane not yet placed whose creator isn't the one above, so a card
-- moves down only past the next creator's card. A pair still touching after that (one creator all that's left at the
-- bottom, or a story's spot after its own place's Event) trades one of its two cards with the nearest card of the same
-- lane, within 20 spots, that sits between two others there: the shortest move first, below first. The first pass
-- doesn't look ahead to a story's spot, so now and then it leaves more touching than the order it was given; that order
-- gets the same trades too, and the one with fewer touching wins (the first pass's on a tie). One creator with more than
-- half a lane still touches: no card is left out.
create or replace function private.never_two_in_a_row(p_who int[], p_lane int[])
returns int[]
language plpgsql
immutable strict
set search_path = ''
as $$
declare
  n int := coalesce(array_length(p_who, 1), 0);
  used boolean[] := array_fill(false, array[n]);
  pick int[] := array_fill(0, array[n]);
  -- Per lane, where its cards not yet placed start.
  first_of int[] := array[1, 1, 1, 1];
  lane int;
  prev int;
  j int;
  take int;
  spare int;
  m int;
  held int;
  greedy int[];
  best int[];
  fewest int;
  touching int;
begin
  for pos in 1..n loop
    lane := p_lane[pos];
    take := null;
    spare := null;
    j := first_of[lane + 1];
    while j <= n loop
      if not used[j] and p_lane[j] = lane then
        spare := coalesce(spare, j);
        if prev is null or p_who[j] <> prev then
          take := j;
          exit;
        end if;
      end if;
      j := j + 1;
    end loop;
    -- Every spot has a card of its lane left: a lane has as many cards as spots.
    take := coalesce(take, spare);
    used[take] := true;
    pick[pos] := take;
    prev := p_who[take];
    while first_of[lane + 1] <= n and (used[first_of[lane + 1]] or p_lane[first_of[lane + 1]] <> lane) loop
      first_of[lane + 1] := first_of[lane + 1] + 1;
    end loop;
  end loop;

  greedy := pick;
  for round in 1..2 loop
    pick := case when round = 1 then greedy else array(select generate_series(1, n)) end;
    -- 20 spots each way: twice the longest move on the live feed (10, 2026-11-13), and a feed one creator fills stays
    -- quick. Each check is plain arithmetic, no query.
    for k in 2..n loop
      continue when p_who[pick[k]] <> p_who[pick[k - 1]];
      <<pair>>
      for d in 1..20 loop
        foreach j in array array[k, k - 1] loop
          foreach m in array array[j + d, j - d] loop
            -- Only a card of the same lane from someone else can go there.
            continue when m < 1 or m > n or p_lane[m] <> p_lane[j] or p_who[pick[m]] = p_who[pick[j]];
            held := pick[m];
            pick[m] := pick[j];
            pick[j] := held;
            exit pair when (m = 1 or p_who[pick[m]] <> p_who[pick[m - 1]])
                       and (m = n or p_who[pick[m]] <> p_who[pick[m + 1]])
                       and (j = 1 or p_who[pick[j]] <> p_who[pick[j - 1]])
                       and (j = n or p_who[pick[j]] <> p_who[pick[j + 1]]);
            pick[j] := pick[m];
            pick[m] := held;
          end loop;
        end loop;
      end loop;
    end loop;
    touching := 0;
    for k in 2..n loop
      if p_who[pick[k]] = p_who[pick[k - 1]] then
        touching := touching + 1;
      end if;
    end loop;
    if fewest is null or touching < fewest then
      best := pick;
      fewest := touching;
    end if;
  end loop;
  return best;
end;
$$;
revoke execute on function private.never_two_in_a_row(int[], int[]) from public;
grant execute on function private.never_two_in_a_row(int[], int[]) to anon, authenticated;

-- Which of the caller's follows each Event touches, by name (codebase-health-4 09): the one follow rule the Town feed
-- and the Event calendar's For you (private.event_care) both read, so a change to it changes both. p_events: each
-- Event's id, with the City board its meeting is of (`board`) and the Group putting it on (`group`), as the caller
-- worked them out. The first that matches names it: a meeting's board, the neighbour who posted it, the Place it's at,
-- was posted as or made with, the page it was posted as or is named for, a Group the caller is in. An Event with
-- none, or posted by the caller, has no row.
create or replace function private.followed_names(p_events jsonb)
returns table (event_id uuid, name text)
language sql
stable
security invoker
set search_path = public
as $$
  -- People (named through the private helper, as profiles read only their own row), Places, the Groups the caller is
  -- in (which count as follows), and the Town's pages and the City's boards (town-feed 37, follows 04, town-feed 27).
  with my_people as materialized (
    select p.id, p.name from private.my_followed_people() p
  ),
  my_places as materialized (
    select pl.name, pl.entry_id
    from public.town_follows f
    join public.places pl on pl.id = f.target_id
    where f.follower_id = auth.uid() and f.target_type = 'place'
  ),
  my_groups as materialized (
    select c.id, c.name
    from public.club_members m
    join public.clubs c on c.id = m.club_id
    where m.user_id = auth.uid() and c.status = 'approved'
  ),
  my_pages as materialized (
    select pg.id, pg.name, lower(pg.source_name) as source
    from public.town_follows f
    join public.town_pages pg on pg.id = f.target_id
    where f.follower_id = auth.uid() and f.target_type = 'page'
  ),
  my_boards as materialized (
    select b.id, b.name
    from public.town_follows f
    join public.city_boards b on b.id = f.target_id
    where f.follower_id = auth.uid() and f.target_type = 'board'
  )
  select s.id, fw.name
  from jsonb_to_recordset(p_events) a (id uuid, board uuid, "group" uuid)
  join public.club_events s on s.id = a.id
  cross join lateral (
    select x.name from (
      -- A meeting's board first (town-feed 27).
      select b.name, 0 as ord from my_boards b where b.id = a.board
      union all
      -- Only a neighbour's own posting names them: a Group's Event never says who posted it, nor one posted as a
      -- Place or an Organizer's page (business-accounts 09), which names that.
      select p.name, 1 from my_people p where p.id = s.submitted_by and s.club_id is null
                                           and s.as_place is null and s.as_page is null
      union all
      select pl.name, 2 from my_places pl where pl.entry_id = s.place_entry_id or pl.entry_id = s.as_place
      union all
      select pg.name, 3 from my_pages pg where pg.id = s.as_page
      union all
      -- A business it was made with (town-feed 58): following either one lifts it, once.
      select pl.name, 2 from my_places pl where pl.entry_id = any(s.collab_entry_ids)
      union all
      -- A page by the name its Events carry: the City, Joetown (town-feed 27).
      select pg.name, 3 from my_pages pg where pg.source = lower(s.source_name)
      union all
      select g.name, 4 from my_groups g where g.id = a."group"
    ) x
    order by x.ord, x.name limit 1) fw
  -- Never your own posting, as New never is.
  where s.submitted_by is distinct from auth.uid()
$$;
revoke all on function private.followed_names(jsonb) from public;
grant execute on function private.followed_names(jsonb) to anon, authenticated;

drop function if exists private.town_feed(timestamptz, boolean, uuid[], boolean);
drop function if exists private.town_feed(timestamptz, boolean, uuid[], boolean, int, uuid[]);

-- p_top_seed (town-feed 73): the open's roll, which the app makes new after an hour or more away. With one, the feed
-- starts with the top five (`top_pick`), the same five for every read with that roll; none (an older app, the Block
-- Party tab, Later Events), no top. p_last_top: the last roll's first cards (live ones, then its top's first), none
-- of which leads the next one.
create function private.town_feed(p_now timestamptz, p_news boolean, p_only uuid[] default null,
                                             p_later boolean default false, p_top_seed int default null,
                                             p_last_top uuid[] default null)
returns table (
  id uuid,
  title text,
  location text,
  image_url text,
  source_name text,
  created_at timestamptz,
  recurrence text,
  leaves_at timestamptz,
  reason text,
  reason_name text,
  score jsonb,
  heart_count int,
  hearted boolean,
  place_picture jsonb,
  description text,
  club_id uuid,
  in_club boolean,
  kind text,
  source_url text,
  -- A post's neighbour: name, photo and the friends they tagged (town-feed 29); null for the rest.
  poster jsonb,
  -- The Event card (codebase-health-2 02); null for news and posts. An Event's title, place, picture, words and
  -- link are its card's: those columns are news' and posts' only (codebase-health-2 03).
  card jsonb
)
language sql
stable
security invoker
set search_path = public
as $$
  with weights as (
    -- The recipe's weights (town-feed 36, 41). Changing one is a migration.
    select '{"interest":3,"friend":3,"follow":3,"new":2,"importance":0.75,"soonHalf":7,"newHalf":24,"acted":0.4,"notInterested":0.3,"repeatHost":0.5,"repeatCampus":0.8,"repeatKind":0.8,"seen":0.6,"seenFloor":0,"town":1.5,"townMiles":4.5,"meeting":0.3,"liveMax":3,"liveHours":12,"newsEvery":5,"top":5,"topFrom":8,"topMine":4,"topYours":2,"topDays":7,"topSoonHalf":14,"topRepeat":0.5,"noAbout":0.5,"noPlace":0.5,"aboutMin":30,"learned":2,"learnedFloor":0.8,"age":2,"mustKnowHours":24,"turn":2,"turnShare":0.25,"turnSeen":5,"turnTown":10,"laterDays":30}'::jsonb as w
  ),
  town as (
    select 'America/Chicago'::text as zone,
           (p_now at time zone 'America/Chicago')::date as today,
           -- Downtown St. Joseph: everyone counts as St. Joseph until a second town opens (town-feed 41).
           45.5641::float8 as lat, -94.3183::float8 as lng,
           -- The town's own teams, whose games a Sports pick follows (BP app onboarding 48). A new town needs its own.
           array['saint-benedict', 'saint-johns', 'kennedy', 'st-johns-prep']::text[] as own_teams
  ),
  -- p_only (feed-load): only these Events and every other Event of their hosts, each host as the spacing
  -- rule keys it (`pool` below: the campus as one, else who puts it on). An Event's points and its
  -- series read only its own host's Events, so these come out exactly as in the whole feed, in the same
  -- order among themselves; only the admin's Score spot and count are the whole feed's. Null: everything.
  only_hosts as (
    select array_agg(distinct case when 'campus' = any(case when e.interests_tagged_at is not null then e.interests
                                                            else array[e.category] end) then 'campus'
                                   else coalesce(e.club_id::text, e.source_name, e.submitted_by::text, '') end) as hosts
    from public.club_events e
    where e.id = any(p_only)
  ),
  me as (
    -- Under 18 (ticket 19): from the caller's birthday; signed out or no birthday counts as grown.
    select coalesce(p.interests, '{}'::text[]) as interests,
           p.birthday is null or p.birthday <= (p_now at time zone 'America/Chicago')::date - interval '18 years'
             as adult
    from (select 1) one
    left join public.town_profiles p on p.user_id = auth.uid()
  ),
  -- What the caller said Not interested to (ticket 21): its host, which sinks its other Events (`hidden_x`). Read once:
  -- asked again for each Event it took 0.65 ms a time.
  hidden as materialized (
    select coalesce(e.club_id::text, e.source_name, e.submitted_by::text, '') as host,
           n.lowers  -- town-feed 22: false for a report
    from private.my_not_interested() n
    join public.club_events e on e.id = n.item_id
  ),
  -- The caller's last visit (town-feed 36): their newest view at least 30 minutes before p_now, so
  -- the visit they're on doesn't count. None yet (a first open, signed out): New reaches back the last
  -- 24 hours only (town-feed 38, `counted`).
  last_visit as (
    select private.my_last_visit(p_now - interval '30 minutes') as at
  ),
  -- What the caller has seen (town-feed 41), by item and Town day. Not for the Event of the day (p_only),
  -- whose order holds through the day.
  my_seen_rows as materialized (
    select v.item_id, v.day, v.times, v.last_at from private.my_seen(p_now) v where p_only is null
  ),
  -- By series, so seeing one date of a repeating Event is seeing them all; a post goes by its own id.
  my_seen as materialized (
    select private.series_key(e.title, e.club_id, e.source_name, e.submitted_by) as series,
           sum(v.times)::int as times,
           coalesce(sum(v.times) filter (where v.day = town.today), 0)::int as today,
           max(v.last_at) as last_at
    from my_seen_rows v
    join public.club_events e on e.id = v.item_id and e.kind = 'event'
    cross join town
    group by 1
  ),
  -- Hosts the caller muted (ticket 21).
  muted as (
    select m.host from public.feed_mutes m where m.user_id = auth.uid()
  ),
  -- What the caller follows of the schools (school-activities 03): each activity starred, named as
  -- "Cathedral Volleyball (girls)" (`ord` 1), then the activities of a whole school followed that play under
  -- another team's name (a co-op, another school's team), named by the school (`ord` 3). The school's other
  -- activities need no row: their Events name the school, which `my_schools` matches with the same label (2).
  -- Read once, each name through sport_base once (town-feed 67): `real_events` asks activity_has_event only
  -- about an activity whose team the Event names and whose name could be the Event's. Asked about every
  -- activity of a followed school for every Event (45 x 1,421), it took 16 s and the feed timed out.
  my_activities as materialized (
    select m.a, m.label, m.ord, coalesce((m.a).fielded_by, (m.a).team_id) as fielder, (m.a).coop as coop,
           private.sport_base((m.a).name) as base, private.sport_gender((m.a).name) as gender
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
  my_schools as (
    select t.id, t.short_name as label
    from public.town_follows f
    join public.teams t on t.uuid = f.target_id
    where f.follower_id = auth.uid() and f.target_type = 'team'
  ),
  -- The people, Places and pages the caller follows, for who sees routine business and whose posts show
  -- (town-feed 37, follows 04): which follow an Event touches is private.followed_names, above.
  my_people as (
    select p.id, p.name from private.my_followed_people() p
  ),
  my_places as (
    select pl.name, pl.entry_id
    from public.town_follows f
    join public.places pl on pl.id = f.target_id
    where f.follower_id = auth.uid() and f.target_type = 'place'
  ),
  my_pages as (
    select pg.id, pg.name, lower(pg.source_name) as source
    from public.town_follows f
    join public.town_pages pg on pg.id = f.target_id
    where f.follower_id = auth.uid() and f.target_type = 'page'
  ),
  -- Each City's name on its Events: an importance 1 Event of one is a meeting (follows 03).
  cities as (
    select lower(pg.source_name) as source from public.town_pages pg where pg.slug = 'city'
  ),
  -- The teams whose games the caller follows, as `real_events` matches them: each activity's own or co-op team, and each
  -- school followed. A game can be the caller's (`school_followed`) only when it names one of these.
  my_teams as materialized (
    select array(select m.fielder from my_activities m
                 union select m.coop from my_activities m where m.coop is not null
                 union select s.id from my_schools s) as ids
  ),
  -- Who may see it (codebase-health-3 01): one rule the Event calendar and the Town pages ask too. Its time window,
  -- order and score stay the feed's own. A series' first date stands for the series, as before: its date is picked
  -- from the Events in the window that pass sign-ups closed, college and a City meeting (`series_ok`), and only then
  -- does the picked date meet the age, middle school, Mute and Not interested rules (`allowed`).
  -- Only what can still be on the feed (a final stays a day past its end: from two days back, or still running a day
  -- ago), and only what can pass `real_events`' game and Varsity rules: a game the caller follows must name one of
  -- `my_teams`. The same Events come out as before, worked out for half as many (launch-ready 35: the 100-person test).
  -- Later Events (p_later, the mix: town-feed 92) reach `laterDays` ahead, so a school follower's far-off games are
  -- never read. A meet's teams are every school of ours in it too (`meet_teams`, town-feed 95): a follower of any
  -- of them sees it.
  window_ids as materialized (
    select array(select e.id from public.club_events e, town
                 where e.status = 'approved' and e.kind = 'event' and e.cancelled_at is null
                   and (e.event_date >= town.today - 2 or e.end_at > p_now - interval '1 day')
                   and (not p_later or e.event_date <= town.today + (select (w->>'laterDays')::int from weights))
                   and ((case when cardinality(e.team_ids) = 2 and e.sport is not null and p_only is null
                                   and not (coalesce('middle_school' = any(e.interests), false)
                                            or concat_ws(' ', e.title, e.what, e.activity_name) ~* 'knowledge bowl')
                              then coalesce(e.importance, 0) >= 4
                              else not e.followers_only end)
                        or (array_append(coalesce(e.team_ids, '{}'), e.activity_team) || coalesce(e.meet_teams, '{}')) && (select mt.ids from my_teams mt))
                   and not coalesce(cardinality(e.team_ids) = 2 and e.sport is not null and p_only is null
                                    and coalesce(e.importance, 0) < 4
                                    and ('middle_school' = any(e.interests)
                                         or e.title ~* ' · (JV|[A-C][0-9]?-squad|[0-9]+th|MS|Middle school)\M'), false)
                   and (p_only is null
                        or case when 'campus' = any(case when e.interests_tagged_at is not null then e.interests
                                                         else array[e.category] end) then 'campus'
                                else coalesce(e.club_id::text, e.source_name, e.submitted_by::text, '') end
                           = any((select h.hosts from only_hosts h)::text[]))) as ids
  ),
  series_ok as materialized (
    select s.id from window_ids w, private.events_shown_to(w.ids, p_now, true, false) s(id)
  ),
  real_events as (
    select e.*,
           coalesce(e.club_id::text, e.source_name, e.submitted_by::text, '') as host,
           private.series_key(e.title, e.club_id, e.source_name, e.submitted_by) as series,
           -- The free-text start: "7 PM", "7:00 PM", "7pm", "noon", "19:00".
           case
             when e.all_day then null
             when lower(btrim(e.start_time)) = 'noon' then 720
             when lower(btrim(e.start_time)) = 'midnight' then 0
             when m12 is not null and m12[1]::int between 1 and 12 and coalesce(m12[2], '0')::int < 60
               then (m12[1]::int % 12) * 60 + coalesce(m12[2], '0')::int + case when m12[3] = 'p' then 720 else 0 end
             when m24 is not null and m24[1]::int < 24 and m24[2]::int < 60
               then m24[1]::int * 60 + m24[2]::int
           end as start_minutes,
           fl.followed as school_followed,
           fl.team as school_team,
           mt.is_meeting,
           mt.board as meeting_board
    from public.club_events e
    -- The teams the Event names and its sport or activity name, through sport_base once (`offset 0` as below)
    -- and only for a caller who follows something of the schools: most don't, and no name is read for them.
    cross join lateral (select x.n, (array_append(coalesce(e.team_ids, '{}'), e.activity_team) || coalesce(e.meet_teams, '{}')) as teams,
                               case when f.follows then private.sport_base(x.n) end as base,
                               case when f.follows then private.sport_gender(x.n) end as gender
                        from (select coalesce(e.sport, e.activity_name) as n) x,
                             (select exists (select 1 from my_activities) as follows) f
                        offset 0) v
    -- The activity or school you follow that this Event is of, by name; null when none. One pick: an
    -- activity you starred, then a school you follow that the Event names, then a school you follow whose
    -- activity plays in it under another team's name; by label within each, so a card keeps its name.
    -- Only an Event naming a school can be one's: the rest skip the activity match. The inner `case` keeps
    -- the order: activity_has_event's team rule and activity_may_have first, both cheap, then the function.
    -- With it, the side of the game it plays as (daily-tab 27): the co-op's when the co-op plays, else its own; the
    -- first pick that is a side, as a school can be named only as the Event's `activity_team` (ROCORI's calendar lists
    -- the River Lakes co-op's games).
    cross join lateral (select case when e.team_ids is not null or e.activity_team is not null or e.meet_teams is not null then
      (select array[(array_agg(x.label order by x.ord, x.label))[1],
                    (array_agg(x.team order by x.ord, x.label) filter (where x.team = any(e.team_ids)))[1]]
       from (select m.label, m.ord,
                    case when m.coop = any(v.teams) then m.coop else m.fielder end as team
             from my_activities m
             where case when (m.fielder = any(v.teams) or m.coop = any(v.teams))
                         and private.activity_may_have(m.base, m.gender, v.n, v.base, v.gender, e.sport is null)
                        then public.activity_has_event(m.a, e) end
             union all
             select s.label, 2, s.id from my_schools s where s.id = any(v.teams)) x
      ) end as pick
                        offset 0) fp
    cross join lateral (select fp.pick[1] as followed, fp.pick[2] as team) fl
    cross join lateral (select
      regexp_match(lower(btrim(e.start_time)), '^(\d{1,2})(?::(\d{2}))?\s*([ap])\.?m\.?$') as m12,
      regexp_match(btrim(e.start_time), '^(\d{1,2}):(\d{2})(?::\d{2})?$') as m24
      -- Read once per Event: without offset 0 Postgres pastes both reads into each of the start's
      -- eleven uses, about 0.2 s a feed (2026-10-31).
      offset 0) t
    -- A City meeting, and the board it belongs to (null for one that matches no board).
    cross join lateral (select m.is_meeting, case when m.is_meeting then public.meeting_board(e) end as board
                        from (select coalesce(e.importance = 1, false)
                                     and exists (select 1 from cities c where c.source = lower(e.source_name))
                                     as is_meeting) m) mt
    cross join town
    where e.status = 'approved'
      and e.kind = 'event'
      -- Only the hosts asked for (p_only), first, so nothing else is worked out for the rest.
      and (p_only is null
           or case when 'campus' = any(case when e.interests_tagged_at is not null then e.interests
                                            else array[e.category] end) then 'campus'
                   else coalesce(e.club_id::text, e.source_name, e.submitted_by::text, '') end
              = any((select h.hosts from only_hosts h)::text[]))
      and e.event_date is not null
      and (e.submitted_by is not null or e.source_name is not null)
      -- What can still be on the feed, as `window_ids`, Later Events `laterDays` ahead. A series' wording reads its 60
      -- days from `labels`.
      and (e.event_date >= town.today - 2 or e.end_at > p_now - interval '1 day')
      and (not p_later or e.event_date <= town.today + (select (w->>'laterDays')::int from weights))
      -- Called off: out of the feed, Hearted or not. Whoever Hearted it or is Going hears it in the bell
      -- (BP app inside-cards 16; until then a Heart kept it here).
      and e.cancelled_at is null
      -- Sign-ups closed, college only, a City meeting.
      and e.id in (select a.id from series_ok a)
      -- Followers only (a JV game, an away game, a banquet): only for those following its activity
      -- or its school (Jesse, 2026-10-25). In the Town feed a game is too, unless it is a Big game, Importance 4 or 5,
      -- which everyone sees, far away or not (BP app game-card 38, Jesse 2026-11-30); Going, a Heart or a friend Going
      -- doesn't keep one ("town feed is more new things"). Middle school's and a Knowledge Bowl keep their own rule
      -- (private.events_shown_to); the Block Party tab's Event of the day (p_only) keeps every game, as before ("they
      -- stay"). Later Events (p_later) go by the list's rule since the mix (town-feed 92).
      -- A game is what draws the game card: two teams and a sport (private.event_game).
      and (case when cardinality(e.team_ids) = 2 and e.sport is not null and p_only is null
                     and not (coalesce('middle_school' = any(e.interests), false)
                              or concat_ws(' ', e.title, e.what, e.activity_name) ~* 'knowledge bowl')
                then coalesce(e.importance, 0) >= 4
                else not e.followers_only end
           or fl.followed is not null)
      -- Varsity only (Jesse, 2026-12-08, game-card 46): a JV, B-, C-squad, grade or middle school game isn't in the
      -- Town feed, followed or not; the Event calendar and the Block Party tab keep it for its followers. A Big game
      -- and the Event of the day as above. " · CI" is adapted sports' own top level: it stays.
      and not coalesce(cardinality(e.team_ids) = 2 and e.sport is not null and p_only is null
                       and coalesce(e.importance, 0) < 4
                       and ('middle_school' = any(e.interests)
                            or e.title ~* ' · (JV|[A-C][0-9]?-squad|[0-9]+th|MS|Middle school)\M'), false)
  ),
  timed as (
    select r.*,
           (r.event_date + make_interval(mins => r.start_minutes)) at time zone town.zone as starts_at,
           coalesce(
             r.end_at,
             -- A game runs about three hours (football), anything else two (game-card 02).
             (r.event_date + make_interval(mins => r.start_minutes)) at time zone town.zone
               + case when r.team_ids is not null then interval '3 hours' else interval '2 hours' end,
             (r.event_date + 1)::timestamp at time zone town.zone
           )
             -- A game whose final is in stays a day past its end (game-card 02); one still being played
             -- (a live score and no final) stays two more hours, so a long game keeps its card (game-card 03).
             + case when r.final_score is not null then interval '1 day'
                    when r.live_score is not null then interval '2 hours' else interval '0' end as leaves_at,
           -- How long it runs, start to end, for what can lead as live (town-feed 56).
           coalesce(r.end_at - (r.event_date + make_interval(mins => r.start_minutes)) at time zone town.zone,
                    case when r.team_ids is not null then interval '3 hours' else interval '2 hours' end) as runs_for
    from real_events r, town
  ),
  -- Each series' wording and first date over its last 60 days, the same for everyone (launch-ready 35): from the
  -- 5-minute copy (`private.feed_series`).
  labels as (
    select l.series, l.recurrence, l.first_date from private.feed_series(p_now) l
  ),
  next_up as (
    select t.*,
           -- A game played on an earlier day whose final is in gives the series' card to the next game: CSB played
           -- Lake Forest Friday and Saturday, and Friday's final hid Saturday's live game (game-card 24).
           row_number() over (partition by t.series
                              order by t.final_score is not null and t.event_date < (p_now at time zone 'America/Chicago')::date,
                                       t.event_date, t.starts_at nulls first, t.id) as nth,
           exists (select 1 from public.event_rsvps r where r.event_id = t.id and r.user_id = auth.uid())
             as going,
           -- The caller's Heart, which is a save now (inside-cards 16).
           exists (select 1 from public.event_likes l where l.event_id = t.id and l.user_id = auth.uid())
             as hearted
    from timed t
    where t.leaves_at > p_now
  ),
  picked as materialized (
    select array(select n.id from next_up n where n.nth = 1) as ids
  ),
  allowed as materialized (
    select s.id from picked w, private.events_shown_to(w.ids, p_now) s(id)
    except
    select h.id from picked w, private.events_hidden_by(w.ids) h(id)
  ),
  shown as (
    select e.*,
           coalesce(e.starts_at, e.event_date::timestamp at time zone town.zone) as sort_at,
           e.event_date - town.today as days_off,
           greatest(0, extract(epoch from coalesce(e.starts_at, e.event_date::timestamp at time zone town.zone) - p_now) / 86400)
             as days_away,
           tg.tags,
           (select array_agg(x order by x) from unnest(tg.tags) x where x = any(me.interests)) as matched,
           -- The group that posted it, else, for a found Event, the group it was found for: worked out
           -- once here (`shown` is read twice, so kept) for the Group lift and the card's Join.
           coalesce(e.club_id, case when e.submitted_by is null and e.source_name is not null
                                    then private.event_group(e.source_name, e.place_entry_id, e.title) end) as group_id
    from next_up e, town, me,
         -- Every interest the tagger gave the Event (ticket 33); one it hasn't reached yet has
         -- its writer's one.
         -- A Knowledge Bowl that isn't high school's or college's is middle school's, its tag or not: Kennedy's (K-8)
         -- had none (watch-every-place 50).
         lateral (select t || case when e.interests_tagged_at is not null and kb.named
                                    and not t && array['middle_school', 'high_school', 'college']
                               then array['middle_school'] else '{}' end as tags
                  from (select case when e.interests_tagged_at is not null then e.interests
                                    else array[e.category] end as t,
                               concat_ws(' ', e.title, e.what, e.activity_name) ~* 'knowledge bowl' as named) kb) tg
    where e.nth = 1
      -- The age rules, middle school, Mute and Not interested, on the date that stands for its series.
      and e.id in (select a.id from allowed a)
      -- The mix (town-feed 92): p_later asks for the Events not yet in, not yet at their show-from day, every one of
      -- the next `laterDays` (`window_ids`); get_town_more orders them with the list's into rounds.
      and (town.today >= coalesce(e.shows_from, e.event_date - 14)) <> p_later
  ),
  -- What the caller's own taps taught the Feed (feed-learns 06): each Event's best key (a tag, an Interest, a host or
  -- team, a place) and how far it lifts (up, 0 to 1) or sinks (down, 0 to 1) the card. Worked out at each read from the
  -- caller's last 60 days of taps, inside a private helper: nobody else's taps, only the Town's rates.
  learned as materialized (
    select l.* from private.my_learned(p_now, array(select s.id from shown s)) l
  ),
  counted as (
    -- The Event card (codebase-health-2 02), the caller's friends Going with it, and Going counted once by the
    -- neighbours the Feed learns from (feed-learns 14: no anonymous, test, banned or admin account), not the card's count.
    select s.*,
           -- A game's side the caller follows, as game.mine (daily-tab 27): the app's Following row says "vs" the
           -- other side and shows this one's logo.
           coalesce(case when s.school_team is not null and jsonb_typeof(ec.card->'game') = 'object'
                         then jsonb_set(ec.card, '{game,mine}',
                                        (select to_jsonb(t.uuid) from public.teams t where t.id = s.school_team)) end,
                    ec.card) as card,
           coalesce(tg.n, 0) as going_n,
           -- Still owed its fair turn (feed-learns 23).
           ts.event_id is not null as turn_owed,
           -- New (town-feed 36, 38, 41): in the feed, posted or its show-from day come, since the caller's
           -- last visit or in the last 24 hours, whichever reaches further back (least() skips a missing
           -- last visit), its series' first date, and no date of it seen yet. Signed out, a found Event has
           -- no poster and no caller: still New.
           coalesce(greatest(s.created_at, coalesce(s.shows_from, s.event_date - 14)::timestamp at time zone town.zone) > least(lv.at, p_now - interval '24 hours')
                    and not s.going and not s.hearted
                    and coalesce(s.submitted_by <> auth.uid(), true)
                    and s.event_date = lb.first_date
                    and sn.series is null, false) as is_new,
           -- What it takes to be live (town-feed 41): its card says so, as every screen reads "Now".
           coalesce((ec.card->>'live_kind')::boolean, false) as live_kind,
           sn.times as seen_times, sn.today as seen_today, sn.last_at as seen_at,
           (ec.card->>'friends_going_at')::timestamptz as friend_at,
           -- How far from town: its own map point, else its place's (town-feed 41).
           sqrt(power((coalesce(s.lat, pt.lat) - town.lat) * 69, 2)
                + power((coalesce(s.lng, pt.lon) - town.lng) * 69 * cos(radians(town.lat)), 2)) as miles,
           coalesce(jsonb_array_length(ec.card->'friends_going'), 0) as friends_n,
           coalesce(ec.card->'friends_going', '[]'::jsonb) as friends_people,
           -- What the caller's taps taught (feed-learns 06), and the key it names.
           coalesce(ln.up, 0) as learned_up, coalesce(ln.down, 0) as learned_down, ln.kind as learned_kind,
           ln.name as learned_name,
           -- What the caller follows that this Event is of, by name: an activity or school first, then
           -- a meeting's board, the neighbour who posted it, the Place it's at, a page (the City,
           -- Joetown), a Group they're in (town-feed 37, 27).
           coalesce(s.school_followed, fw.name) as followed,
           -- How much it is for the caller's gender, 0 to 1 (town-feed 52): its host's or page's mark, else its
           -- Going crowd against the town's mix. No answer, nothing.
           coalesce(gl.lean, 0) as gender_lean,
           -- Whether it is made for the caller's age, 0 or 1 (BP app owner-judge 06): from their birthday.
           coalesce(af.fit, 0) as age_fit,
           -- The part of a long Event on now, else its next (happening-now 04): an artist talk at 3 PM.
           prt.title as part_title, prt.starts_at as part_start, prt.ends_at as part_end
    from shown s
    left join learned ln on ln.item_id = s.id
    -- The follow it touches (codebase-health-4 09): the one rule the Event calendar's For you reads too.
    left join private.followed_names((select jsonb_agg(jsonb_build_object('id', x.id, 'board', x.meeting_board,
                                                                          'group', x.group_id))
                                      from shown x)) fw on fw.event_id = s.id
    cross join last_visit lv
    cross join town
    -- The Event card, friends Going (ticket 28) with it: asked once for every shown Event, from the 5-minute copy
    -- (town-feed 85).
    left join private.feed_cards(array(select x.id from shown x)) ec on ec.id = s.id
    left join private.town_going(array(select x.id from shown x)) tg on tg.event_id = s.id
    left join private.turn_owed(array(select x.id from shown x), p_now, (select (w->>'turnSeen')::int from weights),
                                (select (w->>'turnTown')::int from weights)) ts on ts.event_id = s.id
    left join private.gender_lean(array(select x.id from shown x)) gl on gl.event_id = s.id
    left join private.age_fit(array(select x.id from shown x), p_now) af on af.event_id = s.id
    left join labels lb on lb.series = s.series
    left join my_seen sn on sn.series = s.series
    left join lateral (select pl.lat, pl.lon from public.places pl where pl.entry_id = s.place_entry_id limit 1) pt on true
    -- Read as the Event page reads them (get_event_parts): only a live part, a real happening by its title under 12
    -- hours (town-feed 41); one that is an Event of its own (same_as) has its own card; no stated end, 1 hour.
    left join lateral (
      select p.title, p.starts_at, p.ends_at
      from public.get_event_parts(s.id) p
      where p.live and p.ends_at > p_now
      order by p.starts_at, p.title
      limit 1) prt on true
  ),
  scored as (
    select c.*,
           -- Interests, friends and following count the same and add up (town-feed 41); a second interest
           -- adds nothing.
           (w->>'interest')::float8 * least(coalesce(array_length(c.matched, 1), 0), 1) as interest_pts,
           case when c.friends_n > 0 then (w->>'friend')::float8 else 0 end as friend_pts,
           -- For the caller's gender (town-feed 52): up to an interest's points, and never a reason on the card.
           (w->>'interest')::float8 * c.gender_lean as gender_pts,
           -- For the caller's age (owner-judge 06): 2 points, under a picked Interest's 3, and never a reason on the card.
           (w->>'age')::float8 * c.age_fit as age_pts,
           -- Something you follow (school-activities 03, town-feed 37). A Sports pick follows the town's own teams'
           -- games (BP app onboarding 48, Jesse 2026-11-19: "yes add fix"), never routine business (importance 1); their
           -- followers-only games stay followers only. The host you've been into (ticket 30) is the learned lift now.
           case when c.followed is not null
                     or (coalesce(c.importance, 3) <> 1
                         and 'watch_sports' = any(c.matched) and c.team_ids && (select t.own_teams from town t))
                then (w->>'follow')::float8 else 0 end as follow_pts,
           -- What your taps taught (feed-learns 06): up to 2 points, under a picked Interest's 3; or down to × 0.8,
           -- never hidden. One key, the card's best, never a sum.
           (w->>'learned')::float8 * c.learned_up as learned_pts,
           1 - (1 - (w->>'learnedFloor')::float8) * c.learned_down as learned_x,
           case when c.is_new then (w->>'new')::float8 else 0 end as new_pts,
           -- A fair turn (feed-learns 23; Jesse, 2026-12-03): until 5 neighbours have seen an Event, 1 reader in 4 gets 2
           -- points for it, the same readers for the same Event (by its id and theirs, as the top five's roll mixes), so
           -- each Event reaches someone's first 20. Only once 10 neighbours read the Feed that week: fewer make no small
           -- group (feed-learns 16's 10). Never a reason on the card. Not for the Event of the day (p_only).
           case when p_only is null and auth.uid() is not null and c.turn_owed
                     and ('x' || substr(md5(c.id::text || ':' || auth.uid()::text), 1, 8))::bit(32)::bigint / 4294967296.0
                         < (w->>'turnShare')::float8
                then (w->>'turn')::float8 else 0 end as turn_pts,
           -- Importance, the two agents' 1 to 5 (feed-learns 04): everyone's starting point, 0 to 3 points; one not
           -- rated yet counts as 3.
           (w->>'importance')::float8 * (coalesce(c.importance, 3) - 1) as importance_pts,
           power(0.5, c.days_away / (w->>'soonHalf')::float8) as soon,
           -- Going sinks it; a Heart doesn't (inside-cards 16): you hearted it to keep it in sight.
           case when c.going then (w->>'acted')::float8 else 1 end as acted,
           -- A City meeting, for those who follow its City or board, sits lower (town-feed 27).
           case when c.is_meeting then (w->>'meeting')::float8 else 1 end as meeting_x,
           -- What it is and where (town-feed 78; Jesse, 2026-11-19: "things don't have information ... are lower in the
           -- feed"): no About to speak of, × 0.5; no place, × 0.5. A game's card says what it is.
           case when c.team_ids is null and length(btrim(coalesce(c.description, ''))) < (w->>'aboutMin')::int
                then (w->>'noAbout')::float8 else 1 end
             * case when nullif(btrim(c.location), '') is null and c.place_entry_id is null
                    then (w->>'noPlace')::float8 else 1 end as facts_x,
           -- A host you said Not interested to (ticket 21): × 0.3 for its other Events, with no fade
           -- (town-feed 36). A report hides its item only and lowers nothing (town-feed 22).
           case when exists (select 1 from hidden h where h.lowers and h.host <> '' and h.host = c.host)
                then (w->>'notInterested')::float8 else 1 end as hidden_x,
           case when c.miles <= (w->>'townMiles')::float8 then (w->>'town')::float8 else 1 end as town_x,
           -- Each open you've seen it, with no floor (town-feed 41, 55). On its own day a real happening counts
           -- only that day's, and a friend's Going since you saw it brings it back: both until you see it again.
           greatest((w->>'seenFloor')::float8, power((w->>'seen')::float8,
             case when c.seen_times is null or c.friend_at > c.seen_at then 0
                  when c.live_kind and c.days_off = 0 then c.seen_today
                  else c.seen_times end)) as seen_x
    from counted c, weights
    -- Routine business (importance 1: a church's own round, a club's meeting) reaches only those who follow its place,
    -- host or page, have a friend Going, or are Going or Hearted it; its page still lists it (town-feed 78). A City
    -- meeting has its own rule (private.events_shown_to).
    where (coalesce(c.importance, 3) <> 1 or c.is_meeting
           or c.followed is not null or c.friends_n > 0 or c.going or c.hearted)
  ),
  totals as (
    select c.*,
           (1 + c.friend_pts + c.follow_pts + c.interest_pts + c.gender_pts + c.age_pts + c.new_pts + c.importance_pts + c.learned_pts + c.turn_pts)
             * c.soon * c.acted * c.hidden_x * c.meeting_x * c.town_x * c.seen_x * c.facts_x * c.learned_x as base,
           -- Which pool it is in, for the Score line: yours or discovery; your own Going in neither.
           case when c.going then null
                else c.friend_pts + c.follow_pts + c.learned_pts > 0 end as yours,
           -- A real happening on right now that runs under 12 hours (town-feed 41, 56): it stays on top while it's on,
           -- however often you've seen it. The Event calendar's For you leads with the same (DailyEvent.leadsNow).
           p_only is null and not p_later and c.live_kind and c.starts_at <= p_now and p_now < c.leaves_at
             and c.final_score is null and c.hidden_x = 1
             and c.runs_for < make_interval(hours => (select (w->>'liveHours')::int from weights))
           -- Or a part of it is on (happening-now 04): the Event's card is live while its artist talk is.
           or coalesce(p_only is null and not p_later and c.part_start <= p_now and p_now < c.part_end
                       and c.final_score is null and c.hidden_x = 1
                       and c.part_end - c.part_start < make_interval(hours => (select (w->>'liveHours')::int from weights)),
                       false) as live_ok,
           -- The same, starting within the hour (happening-now 02): it takes the top after what's on now.
           p_only is null and not p_later and c.live_kind and p_now < c.starts_at and c.starts_at <= p_now + interval '1 hour'
             and c.final_score is null and c.hidden_x = 1
             and c.runs_for < make_interval(hours => (select (w->>'liveHours')::int from weights))
           or coalesce(p_only is null and not p_later and p_now < c.part_start and c.part_start <= p_now + interval '1 hour'
                       and c.final_score is null and c.hidden_x = 1
                       and c.part_end - c.part_start < make_interval(hours => (select (w->>'liveHours')::int from weights)),
                       false) as soon_ok,
           -- The reason: something you follow says so first (school-activities 03), then a friend
           -- Going, what your taps taught (feed-learns 06), New, an interest. A Sports pick's own-team game says its interest.
           case when c.followed is not null then 'follow'
                when c.friends_n > 0 then 'friend'
                when c.learned_pts > 0 then 'learned'
                when c.is_new then 'new'
                when c.interest_pts > 0 then 'interest' end as lift
    from scored c
  ),
  -- Town news (ticket 35): a place's specials, deals and new things, and town news, road work and closures too. Its
  -- card, the time it shows and when it leaves are the News card's (private.news_cards, codebase-health-3 02), as
  -- Following and Liked read them. Only for an app that asks (p_news): an older one can't read a row without a date.
  news as (
    select n.id, n.title, n.blurb, n.category, n.source_name, n.source_url, n.shows_at as published_at, n.place_entry_id,
           n.leaves_at, n.importance, n.image_url, n.poster, n.place_picture, n.heart_count, n.hearted,
           -- Must-know (feed-learns 05): both agents marked it a real alert, and it went up in the last 24 hours.
           n.must_know and p_now < n.shows_at + make_interval(hours => (w->>'mustKnowHours')::int) as must_know,
           (select array_agg(x order by x) from unnest(n.interests) x where x = any(me.interests)) as matched
    from private.news_cards(array(select b.id from public.board_items b
                                  where p_news and not p_later and b.status = 'published'
                                    and b.published_at > p_now - interval '30 days' and b.published_at <= p_now), p_now) n
    cross join weights
    cross join me
    -- Not from a host you muted (ticket 21): a found Event's host is its place's name, as news's is.
    where not exists (select 1 from muted m where m.host = n.source_name)
      -- Nor one you said Not interested to (news-menu).
      and not exists (select 1 from public.news_hides h where h.user_id = auth.uid() and h.item_id = n.id)
      and (me.adult or not private.adults_only(n.place_entry_id, null, n.title || ' ' || coalesce(n.blurb, '')))
      -- Routine business (importance 1, feed-learns 05; Jesse, 2026-11-22) reaches only those who follow its place or page,
      -- as a level 1 Event does.
      and (coalesce(n.importance, 3) <> 1 or n.must_know
           or exists (select 1 from my_places pl where pl.entry_id = n.place_entry_id)
           or exists (select 1 from my_pages pg where pg.source = lower(n.source_name)))
  ),
  -- A neighbour's post (town-feed 29, BP app references/post-screen): their own words, maybe a photo and a
  -- Place, from the last 7 days, once the instant check said yes. Only for an app that asks (p_news), as
  -- news: an older app can't read a row without a date. A Friends-only post reaches only the poster and
  -- their friends: the read rule on club_events keeps it from everyone else, here too (security invoker).
  -- This week's posts, before the checks on who may see them (`posts`).
  week_posts as not materialized (
    select e.id, e.title, e.location, e.image_url, e.image_aspect, e.more_photos, e.friends_only, e.created_at,
           e.submitted_by, e.tagged, e.at_names, e.submitted_by = auth.uid() as mine,
           -- Posted as a Place or an Organizer's page (business-accounts 09): its host is that, and its followers follow it.
           e.as_place, e.as_page, coalesce(e.as_place, e.as_page::text, e.submitted_by::text) as author,
           (e.as_place in (select pl.entry_id from my_places pl) or e.as_page in (select pg.id from my_pages pg)) as as_followed
    from public.club_events e
    where p_news and not p_later
      and e.kind = 'post' and e.status = 'approved'
      and e.created_at > p_now - interval '7 days' and e.created_at <= p_now
  ),
  -- Yours and those of the people you follow (friends follow each other), then the newest 200 of everyone else's
  -- (feed-learns 18): with every post of the week, an open at 50,000 people took 20 s. Each `offset 0` keeps the checks
  -- after the read, so they run for these posts only, newest first until 200 pass.
  posts as (
    select p.*, true as followed
    from (select auth.uid() as id union select mp.id from my_people mp) f
    -- Yours, and the people you follow's own (one they posted as a Place is the Place's, below).
    cross join lateral (select w.* from week_posts w
                        where w.submitted_by = f.id and (w.mine or (w.as_place is null and w.as_page is null)) offset 0) p
    -- Yours, or a real, named neighbour's, neither of you blocking the other.
    where private.shows_poster(p.submitted_by)
      and not exists (select 1 from muted m where m.host = p.author)
      -- Not interested or a report keeps out that post alone, by its id: photo-only posts share an
      -- empty title, so the series key would hide them all.
      and not exists (select 1 from private.my_not_interested() n where n.item_id = p.id)
    union all
    -- A Place's or an Organizer's page's you follow (business-accounts 09).
    select p.*, true
    from week_posts p
    where p.as_followed and not p.mine
      and private.shows_poster(p.submitted_by)
      and not exists (select 1 from muted m where m.host = p.author)
      and not exists (select 1 from private.my_not_interested() n where n.item_id = p.id)
    union all
    -- The same three checks as one test per post, which Postgres can't turn into a join that reads every post first.
    (select p.*, false
     from (select w.* from week_posts w order by w.created_at desc, w.id offset 0) p
     where (select p.submitted_by is distinct from auth.uid()
                   and not (p.as_place is null and p.as_page is null
                            and exists (select 1 from my_people mp where mp.id = p.submitted_by))
                   and not coalesce(p.as_followed, false)
                   and private.shows_poster(p.submitted_by)
                   and not exists (select 1 from muted m where m.host = p.author)
                   and not exists (select 1 from private.my_not_interested() n where n.item_id = p.id))
     order by p.created_at desc, p.id
     limit 200)
  ),
  -- What your taps taught (feed-learns 06), for News and posts as for Events.
  learned_rest as materialized (
    select l.* from private.my_learned(p_now, array(select n.id from news n) || array(select p.id from posts p)) l
  ),
  news_scored as (
    -- News on the Events' scale (feed-learns 05; Jesse, 2026-11-29): a post's recipe by age, 1 plus your interest, its
    -- importance and what your taps taught (no lower than × 0.8), the whole halving every 24 hours. A place's stories are
    -- placed best first, each further one counting half, as a host's Events are; a must-know is none of them. One you've
    -- seen is out of the feed, a must-know aside: it stays its 24 hours unless you hide it.
    select n.*, n.raw * power((w->>'repeatHost')::float8, n.of_place - 1) as score
    from (select n.*, row_number() over (partition by n.must_know, n.source_name order by n.raw desc, n.published_at desc, n.id) as of_place
          from (select n.*,
                       (1 + (w->>'interest')::float8 * case when n.matched is not null then 1 else 0 end
                          + (w->>'importance')::float8 * (coalesce(n.importance, 3) - 1)
                          + (w->>'learned')::float8 * coalesce(ln.up, 0))
                         * (1 - (1 - (w->>'learnedFloor')::float8) * coalesce(ln.down, 0))
                         * power(0.5, greatest(extract(epoch from p_now - n.published_at), 0) / 3600 / (w->>'newHalf')::float8) as raw,
                       case when n.matched is null and ln.up > 0 then ln.name end as learned_name
                from news n
                cross join weights
                left join learned_rest ln on ln.item_id = n.id
                where n.must_know
                   or not exists (select 1 from public.news_views v where v.item_id = n.id and v.user_id = auth.uid())) n) n
    cross join weights
  ),
  posts_scored as (
    -- An Event's recipe by age instead of day (town-feed 29): 1, plus following for your own post or one from
    -- someone you follow (friends follow each other), plus New, plus what your taps taught (feed-learns 06), the whole
    -- halving every 24 hours and sinking as you see it (town-feed 41) and as your taps say (no lower than × 0.8).
    -- `followed` goes on the row too (daily-tab 23): the Block Party tab's Following shows these posts.
    select p.*,
           (1 + case when p.followed then (w->>'follow')::float8 else 0 end
              + case when not p.mine and p.created_at > least(lv.at, p_now - interval '24 hours')
                          and not exists (select 1 from my_seen_rows v where v.item_id = p.id)
                     then (w->>'new')::float8 else 0 end
              + (w->>'learned')::float8 * coalesce(ln.up, 0))
             * (1 - (1 - (w->>'learnedFloor')::float8) * coalesce(ln.down, 0))
             * power(0.5, extract(epoch from p_now - p.created_at) / 3600 / (w->>'newHalf')::float8)
             * greatest((w->>'seenFloor')::float8, power((w->>'seen')::float8,
                 coalesce((select sum(v.times) from my_seen_rows v where v.item_id = p.id), 0))) as base,
           case when ln.up > 0 then ln.name end as learned_name
    from posts p
    cross join weights
    cross join last_visit lv
    left join learned_rest ln on ln.item_id = p.id
  ),
  -- Live first (town-feed 41, 56): up to 3, what you're Going to, then the most yours (interests, friends Going,
  -- following, gender, your town), then most Going, then importance, then the latest to start. Then what starts
  -- within the hour, soonest first, then the same (happening-now 02).
  live_now as (
    select t.id, row_number() over (order by t.live_ok desc, case when not t.live_ok then case when p_now < t.part_start then t.part_start else t.starts_at end end,
                                             t.going desc,
                                             (1 + t.friend_pts + t.follow_pts + t.interest_pts + t.gender_pts + t.age_pts + t.learned_pts) * t.town_x desc,
                                             t.going_n desc, coalesce(t.importance, 3) desc, t.starts_at desc, t.id) as nth
    from totals t
    where t.live_ok or t.soon_ok
  ),
  -- The top five (town-feed 73; Jesse, 2026-11-17: "feel like there's big events going on", "make it personable", "mixed
  -- up a little bit too. Each time"). Real happenings from today to 7 days ahead, not on top as live already. Big first:
  -- importance, a friend Going and the Going count, each a doubling; yours (an interest) two steps more, and what your taps
  -- taught (feed-learns 06) up to two thirds of that, as its points are to an interest's (town-feed 76; Jesse, 2026-11-17:
  -- "doesn't necessarily have to be a big event. just meant for that person"), so what you like comes before what's big, and a 5 the whole Town turns out for ties a 3 you like; soonest a little; one that repeats (a weekly class, bingo night) counts half, as no big night out.
  -- Going, seen, Not interested and a meeting sink it as they sink the rest.
  top_pool as (
    select t.id, x.mine,
           lower(btrim(coalesce(nullif(t.card->>'club_name', ''), nullif(t.card->>'source_name', ''), t.host))) as creator,
           power(2, coalesce(t.importance, 3)
                    + (w->>'topYours')::float8 * case when t.matched is not null then 1
                                                      else t.learned_pts / (w->>'interest')::float8 end
                    + case when t.friends_n > 0 then 1 else 0 end
                    + coalesce(t.going_n, 0)::float8 / (coalesce(t.going_n, 0) + 10))
             * power(0.5, t.days_away / (w->>'topSoonHalf')::float8)
             * t.acted * t.hidden_x * t.meeting_x * t.town_x * t.seen_x * t.facts_x * t.learned_x
             * case when lb.recurrence is not null then (w->>'topRepeat')::float8 else 1 end as weight
    from totals t
    left join labels lb on lb.series = t.series
    cross join weights
    cross join town
    cross join lateral (select t.matched is not null or t.learned_pts > 0 as mine) x
    where p_top_seed is not null and p_only is null and not p_later
      and t.live_kind and t.final_score is null
      and t.event_date <= town.today + (w->>'topDays')::int
      and not exists (select 1 from live_now l where l.id = t.id and l.nth <= (w->>'liveMax')::int)
  ),
  -- The best 8 yours and the best 8 not yours (town-feed 76: when the best 8 were all yours, the spot yours can't take
  -- stood empty), one per creator, each mixed up a little by the roll: its weight moves up to a quarter either way, so
  -- Events about as good trade places from roll to roll, and one twice as good (big, or yours) always stays ahead of
  -- one that isn't. The same roll mixes the same.
  top_best as (
    select b.*, b.weight * (0.75 + 0.5 * ('x' || substr(md5(b.id::text || ':' || p_top_seed), 1, 8))::bit(32)::bigint
                                      / 4294967296.0) as key
    from (select c.*, row_number() over (partition by c.mine order by c.weight desc, c.id) as nth
          from (select p.*, row_number() over (partition by p.creator order by p.weight desc, p.id) as of_creator
                from top_pool p) c
          where c.of_creator = 1 and c.weight > 0) b
    where b.nth <= (select (w->>'topFrom')::int from weights)
  ),
  -- Five of them, the highest after the mix, at most 4 yours, so one spot is the town's biggest (town-feed 76); the
  -- last roll's first goes to the back.
  top_pick as (
    select y.id, row_number() over (order by coalesce(y.id = any(p_last_top), false), y.key desc, y.id) as top
    from (select y.* from (select b.*, row_number() over (partition by b.mine order by b.key desc, b.id) as of_mine
                           from top_best b) y
          where not y.mine or y.of_mine <= (select (w->>'topMine')::int from weights)
          order by y.key desc, y.id
          limit (select (w->>'top')::int from weights)) y
  ),
  pool as (
    -- The campus's Events space as one host's (onboarding 21): Campus lifts them, and CSB and SJU's
    -- dozen calendars can't fill the top of the feed between them.
    select t.id, case when 'campus' = any(t.tags) then 'campus' else t.host end as host, t.base, t.sort_at, t.title,
           coalesce(t.category, t.id::text) as kind, l.nth as live, tp.top,
           -- Who the card says made it (town-feed 66): its group, else its source, else the neighbour who posted it.
           lower(btrim(coalesce(nullif(t.card->>'club_name', ''), nullif(t.card->>'source_name', ''), t.host))) as creator
    from totals t
    left join live_now l on l.id = t.id and l.nth <= (select (w->>'liveMax')::int from weights)
    left join top_pick tp on tp.id = t.id
    union all
    -- Posts among the Events, their poster as their host, so a second one from the same neighbour
    -- counts half (the spacing rule below).
    select p.id, p.author, p.base, p.created_at, p.title, p.id::text, null::bigint, null::bigint,
           p.author
    from posts_scored p
  ),
  -- The spacing rules (town-feed 36, 41): each further item from a host counts half, each further one of a kind
  -- counts 0.8. A host's or kind's items are always placed best first, so this is its place among them. Live
  -- cards are placed apart; the Event of the day (p_only) reads only some hosts, so never the kind.
  spaced as (
    select p.*,
           power((select (w->>case when p.host = 'campus' then 'repeatCampus' else 'repeatHost' end)::float8 from weights),
                 row_number() over (partition by p.live is null, p.host order by p.base desc, p.sort_at, p.title, p.id) - 1)
           * case when p_only is null and p.live is null
                  then power((select (w->>'repeatKind')::float8 from weights),
                             row_number() over (partition by p.live is null, p.kind order by p.base desc, p.sort_at, p.title, p.id) - 1)
                  else 1 end
             as spacing
    from pool p
  ),
  ordered as (
    select s.id, s.spacing, s.live, s.top, s.creator, s.base * s.spacing as score,
           -- Later Events (town-feed 23) by their start, not their points. Live, then the top five (town-feed 73).
           row_number() over (order by case when p_later then s.sort_at end, s.live nulls last, s.top nulls last,
                                       s.base * s.spacing desc,
                                       s.sort_at, s.title, s.id) as nth
    from spaced s
  ),
  first_cards as (
    select (select (w->>'newsEvery')::int from weights) as every, (select count(*) from ordered) as events,
           -- Live cards and the top five lead, with no News between them.
           (select count(*) from ordered o where o.live is not null or o.top is not null) as k
  ),
  -- News by its score among the Events (feed-learns 05): each story goes after the Events that score higher, but at most one
  -- card in 5 is News (`every`), so a story the cap pushes down waits for the next open spot, never two together. Story i
  -- (by score) lands at spot every * i + the most of (want_j - every * j) over the stories at or above it, `want` being
  -- its spot with no cap. One whose spot falls past the last Event waits for a later open; a town with next to no Events
  -- shows what it has.
  news_want as (
    select n.id, n.source_name, n.i,
           c.k + (select count(*) from ordered o where o.live is null and o.top is null and o.score > n.score) + n.i as want
    from (select n.id, n.source_name, n.score,
                 row_number() over (order by n.score desc, n.published_at desc, n.id) as i
          from news_scored n where not n.must_know) n
    cross join first_cards c
  ),
  news_spots as (
    select w.id, w.source_name, w.i, w.spot
    from (select w.*, c.every * w.i + max(w.want - c.every * w.i) over (order by w.i) as spot
          from news_want w cross join first_cards c) w
    cross join first_cards c
    where w.spot - w.i <= c.events or c.events - c.k < c.every - 1
  ),
  -- A must-know (feed-learns 05) goes first, the newest first, outside the cap. Then Events and posts, each after the
  -- stories placed above it.
  spots as (
    select x.id, x.spacing, x.lane, x.creator, row_number() over (order by x.place, x.id)::int as spot
    from (
      -- Its own lane (3), so the creator rule never moves it off the top.
      select n.id, 1::float8 as spacing, 3 as lane, lower(btrim(n.source_name)) as creator,
             row_number() over (order by n.published_at desc, n.id) - 1000000 as place
      from news_scored n
      where n.must_know
      union all
      select o.id, o.spacing, case when o.live is null and o.top is null then 1 else 0 end, o.creator,
             o.nth + (select count(*) from news_spots ns where ns.spot - ns.i < o.nth)
      from ordered o
      union all
      select ns.id, 1::float8, 2, lower(btrim(ns.source_name)), ns.spot
      from news_spots ns
    ) x
  ),
  -- The same creator never twice in a row (town-feed 66, Jesse 2026-11-13): the Town feed only. The Block Party tab
  -- (p_only) may show one twice, and Later Events (p_later) keep their date order.
  in_a_row as (
    select array_agg(s.id order by s.spot) as ids,
           private.never_two_in_a_row(array_agg(s.who order by s.spot), array_agg(s.lane order by s.spot)) as pick
    from (select s.id, s.spot, s.lane, dense_rank() over (order by coalesce(s.creator, s.id::text))::int as who
          from spots s) s
    where p_only is null and not p_later
  ),
  placed as (
    select s.id, s.spacing, coalesce(r.spot, s.spot) as spot
    from spots s
    -- Each card's new spot, by pairing the two lists' places (feed-learns 18): an array lookup per card was guessed
    -- at 10 rows and took 10 s at 50,000 people.
    left join (select i.id, k.spot::int as spot
               from in_a_row a, unnest(a.ids) with ordinality i(id, n), unnest(a.pick) with ordinality k(pick, spot)
               where k.pick = i.n) r on r.id = s.id
  ),
  feed_rows (id, title, location, image_url, source_name, created_at, recurrence, leaves_at, reason, reason_name, score, heart_count, hearted, place_picture, description, club_id, in_club, kind, source_url, poster, card, spot) as (
  -- An Event's title, place, picture, words and link are its card's (codebase-health-2 03).
  select e.id, null::text, null::text, null::text, null::text, null::timestamptz,
         l.recurrence,
         e.leaves_at,
         -- A game whose final is in says so: a day reason ("Happening today") or a friend Going reads
         -- wrong on a game that's over (game-card 02).
         case when e.final_score is not null then 'final'
              when e.lift = 'follow' then 'follow'
              else coalesce(e.lift, case when e.days_off <= 0 then 'today' when e.days_off = 1 then 'tomorrow' else 'soon' end)
         end,
         case when e.final_score is not null then null
              when e.lift = 'follow' then e.followed
              when e.lift = 'interest' then e.matched[1]
              when e.lift = 'friend' then e.friends_people->0->>'name'
              when e.lift = 'learned' then e.learned_name end,
         -- The Score line (ticket 18): the keys the shipped app reads stay, the dropped parts at 0.
         case when public.is_admin() then jsonb_build_object(
           'interest', e.interest_pts, 'gender', e.gender_pts, 'age', e.age_pts, 'yours', e.friend_pts + e.follow_pts, 'new', e.new_pts,
           'turn', e.turn_pts,
           'friend', e.friend_pts,
           'follow', e.follow_pts, 'tapped', 0,
           -- What your taps taught (feed-learns 06): its points, its sink and its key, as "tag: poetry".
           'learned', round(e.learned_pts::numeric, 4), 'learnedX', round(e.learned_x::numeric, 4),
           'learnedKey', e.learned_kind || ': ' || e.learned_name,
           'town', e.town_x, 'seen', e.seen_x, 'facts', e.facts_x, 'live', e.live_ok,
           'popular', 0, 'size', 0, 'sizeStep', 1, 'importance', e.importance_pts,
           'daysAway', round(e.days_away::numeric, 2), 'soon', round(e.soon::numeric, 4),
           'acted', e.acted, 'notInterested', e.hidden_x, 'spacing', p.spacing,
           'newSpot', e.is_new, 'pool', case when e.yours then 'yours' when not e.yours then 'discovery' end,
           'total', round((e.base * p.spacing)::numeric, 4),
           -- The top five's (town-feed 73): its place among them, and its weight there.
           'top', tk.top, 'topWeight', round(tw.weight::numeric, 4),
           'spot', p.spot, 'of', count(*) over ())
         end,
         -- The Heart is the card's now (inside-cards 16); these two stay for builds that read them here.
         (e.card->>'heart_count')::int,
         e.hearted,
         null::jsonb, null::text,
         -- The approved group putting it on, and whether the caller is in it (rsvp-and-groups 07).
         case when c.status = 'approved' then c.id end,
         coalesce(c.status = 'approved' and auth.uid() is not null
           and exists (select 1 from public.club_members m where m.club_id = c.id and m.user_id = auth.uid()), false),
         'event'::text, null::text,
         null::jsonb,
         -- The Event card (codebase-health-2 02): its game, host picture, friends Going, link and the rest. With a part
         -- on now or still to come, that part (happening-now 04), for its time line: "Now · Artist talk".
         case when e.part_title is null then e.card
              else e.card || jsonb_build_object('part', jsonb_build_object(
                'title', e.part_title, 'starts_at', e.part_start, 'ends_at', e.part_end, 'live', true)) end,
         p.spot
  from totals e
  join placed p on p.id = e.id
  left join top_pick tk on tk.id = e.id
  left join top_pool tw on tw.id = e.id
  -- The group that posted it, else, for a found Event, the group it was found for.
  left join public.clubs c on c.id = e.group_id
  left join labels l on l.series = e.series
  union all
  -- A news item's row: its News card's columns (private.news_cards), nulls and zeros for the rest.
  select n.id, n.title, null::text, n.image_url, n.source_name, n.published_at,
         null::text, n.leaves_at,
         case when n.matched is not null then 'interest' when n.learned_name is not null then 'learned' end,
         coalesce(n.matched[1], n.learned_name),
         -- Its hearts, every account's, and whether the caller gave one (inside-cards 22), as an Event's card says.
         -- The Score line (feed-learns 05): its importance, must-know and score.
         case when public.is_admin() then jsonb_build_object(
           'importance', coalesce(n.importance, 3), 'mustKnow', n.must_know, 'total', round(n.score::numeric, 4),
           'spot', s.spot, 'of', count(*) over ()) end,
         n.heart_count, n.hearted, n.place_picture,
         n.blurb, null::uuid, false,
         'news'::text, n.source_url,
         n.poster,
         null::jsonb, s.spot
  from news_scored n
  join placed s on s.id = n.id
  union all
  -- A post's row (town-feed 29): its words as the title, its Place and photo, its hearts, and who
  -- posted it; nulls and zeros for the rest.
  select p.id, p.title, p.location, p.image_url, null::text, p.created_at,
         null::text, p.created_at + interval '7 days',
         -- From you or someone you follow it says so, with their name, as an Event's row does (daily-tab 23: the
         -- Block Party tab's Following shows these); a stranger's says nothing.
         case when p.followed then 'follow' when p.learned_name is not null then 'learned' end,
         case when p.followed then pp.poster->>'name' else p.learned_name end, null::jsonb,
         private.heart_count(p.id),
         exists (select 1 from public.event_likes h where h.event_id = p.id and h.user_id = auth.uid()),
         null::jsonb,
         null::text, null::uuid, false,
         'post'::text, null::text,
         -- and the post's own: its photo's shape, which sets the card's before the photo loads, its photos after the
         -- first in the poster's order (town-feed 46), whether only friends see it, which its card says, and the
         -- @names in its words still good for you (town-feed 60).
         pp.poster || jsonb_strip_nulls(jsonb_build_object('aspect', p.image_aspect, 'more_photos', p.more_photos,
                                                           'friends_only', p.friends_only,
                                                           'at_names', private.post_at_names(p.at_names),
                                                           -- Its comments as its sheet lists them (backlog 38).
                                                           'comments', private.comment_count(p.id))),
         null::jsonb,
         s.spot
  from posts_scored p
  join placed s on s.id = p.id
  cross join lateral (select private.post_poster(p.submitted_by, p.tagged, p.as_place, p.as_page) as poster) pp
  )
  select r.id, r.title, r.location, r.image_url, r.source_name, r.created_at, r.recurrence, r.leaves_at,
         r.reason, r.reason_name, r.score, r.heart_count, r.hearted, r.place_picture, r.description,
         r.club_id, r.in_club, r.kind, r.source_url, r.poster, r.card
  from feed_rows r
  order by r.spot;
$$;
revoke execute on function private.town_feed(timestamptz, boolean, uuid[], boolean, int, uuid[]) from public;
grant execute on function private.town_feed(timestamptz, boolean, uuid[], boolean, int, uuid[]) to anon, authenticated;

-- The Town feed, as every app reads it: the body is private.town_feed's.
drop function if exists public.get_town_feed(timestamptz, boolean, boolean);
drop function if exists public.get_town_feed(timestamptz, boolean, boolean, int, uuid[]);

-- p_top_seed and p_last_top: the open's roll and the last roll's first cards (town-feed 73); an app that sends neither
-- gets the feed as before.
create function public.get_town_feed(p_now timestamptz default now(), p_news boolean default false,
                                      p_later boolean default false, p_top_seed int default null,
                                      p_last_top uuid[] default null)
returns table (
  id uuid,
  title text,
  location text,
  image_url text,
  source_name text,
  created_at timestamptz,
  recurrence text,
  leaves_at timestamptz,
  reason text,
  reason_name text,
  score jsonb,
  heart_count int,
  hearted boolean,
  place_picture jsonb,
  description text,
  club_id uuid,
  in_club boolean,
  kind text,
  source_url text,
  -- A post's neighbour: name, photo and the friends they tagged (town-feed 29); null for the rest.
  poster jsonb,
  -- The Event card (codebase-health-2 02); null for news and posts. An Event's title, place, picture, words and
  -- link are its card's: those columns are news' and posts' only (codebase-health-2 03).
  card jsonb
)
language sql
stable
security invoker
set search_path = public
as $$
  select * from private.town_feed(p_now, p_news, null, p_later, p_top_seed, p_last_top);
$$;
grant execute on function public.get_town_feed(timestamptz, boolean, boolean, int, uuid[]) to anon, authenticated;
