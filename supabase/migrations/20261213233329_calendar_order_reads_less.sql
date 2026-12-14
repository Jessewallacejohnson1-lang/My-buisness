-- BP app launch-ready 36: the Event calendar's order asks the database for less.
--
-- The 50-person run (launch-ready 15, 2026-12-13): 7 of 50 signed-in calendar reads with the order
-- (get_town_calendar_mine(p_now, p_order => true)) passed their 8 s limit. One alone on live, a new account: the order
-- 150 ms, of it event_care 118 ms. Two steps took most of that, and neither changes a number:
--   private.event_care  The Groups the reader is in (my_groups) were worked out again for each of the 157 Events, each
--                       time reading every Group under its row rules and naming each Event's Group 16 times: 77 ms.
--                       The reader's follows (schools, people, Places, Groups, pages, boards) are now worked out once
--                       (materialized). Copied from 20261206025514_calendar_for_you.sql, the only one that makes it.
--   private.my_learned  A reader with no taps in the last 60 days still worked out every card's keys: 22 ms, and
--                       nothing came of it (up and down 0, so no row). Now it stops first. The Town feed calls it too.
--                       Copied from 20261130175128_feed_graph.sql, the newest that makes it.
-- Live, read only, the new account: event_care 118 to 19 ms.
--
-- Roll back: re-run event_care from 20261206025514_calendar_for_you.sql (as create or replace) and my_learned from
-- 20261130175128_feed_graph.sql.

create or replace function private.event_care(p_events uuid[], p_now timestamptz)
returns table (event_id uuid, points float8, fits boolean)
language sql
stable
security invoker
set search_path = public
as $$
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
  my_people as materialized (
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
    select pg.name, lower(pg.source_name) as source
    from public.town_follows f
    join public.town_pages pg on pg.id = f.target_id
    where f.follower_id = auth.uid() and f.target_type = 'page'
  ),
  my_boards as materialized (
    select b.id, b.name
    from public.town_follows f
    join public.city_boards b on b.id = f.target_id
    where f.follower_id = auth.uid() and f.target_type = 'board'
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
    cross join lateral (select x.n, array_append(coalesce(e.team_ids, '{}'), e.activity_team) as teams,
                               case when f.follows then private.sport_base(x.n) end as base,
                               case when f.follows then private.sport_gender(x.n) end as gender
                        from (select coalesce(e.sport, e.activity_name) as n) x,
                             (select exists (select 1 from my_activities) as follows) f
                        offset 0) v
    cross join lateral (select case when e.team_ids is not null or e.activity_team is not null then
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
    left join lateral (
      select x.name from (
        select b.name, 0 as ord from my_boards b where b.id = s.meeting_board
        union all
        select p.name, 1 from my_people p where p.id = s.submitted_by and s.club_id is null
        union all
        select pl.name, 2 from my_places pl where pl.entry_id = s.place_entry_id
        union all
        select pl.name, 2 from my_places pl where pl.entry_id = any(s.collab_entry_ids)
        union all
        select pg.name, 3 from my_pages pg where pg.source = lower(s.source_name)
        union all
        select g.name, 4 from my_groups g where g.id = s.group_id
      ) x
      order by x.ord, x.name limit 1) fw
      on s.school_followed is null and s.submitted_by is distinct from auth.uid()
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
$$;

create or replace function private.my_learned(p_now timestamptz, p_ids uuid[])
returns table (item_id uuid, up float8, down float8, kind text, name text)
language sql
stable
security definer
set search_path = ''
as $$
  with best as (
    -- One key per card, its best: a key the caller never met counts as the Town's rate, so a card sinks only when
    -- every key it carries does.
    select distinct on (m.item_id) m.*
    from private.key_chances(p_now, auth.uid(), p_ids) m
    -- No taps in the last 60 days: every card is at the Town's rate, so nothing moves (up and down 0). Skip the
    -- work (about 20 ms on live).
    where exists (select 1 from private.card_outcomes(p_now, auth.uid()))
    order by m.item_id, m.up - m.down desc, m.kind, m.key
  )
  select x.* from (
    select b.item_id, b.up, b.down, b.kind,
           case b.kind
             when 'host' then coalesce((select c.name from public.clubs c where c.id::text = b.key),
                                       (select p.display_name from public.town_profiles p where p.user_id::text = b.key),
                                       b.key)
             -- As "Saint John's Soccer"; a team with no row is named by the card's host (town-feed 39).
             when 'team' then coalesce((select t.short_name from public.teams t where t.id = split_part(b.key, '|', 1))
                                         || ' ' || (select e.sport from public.club_events e where e.id = b.item_id),
                                       (select coalesce(c.name, e.source_name) from public.club_events e
                                        left join public.clubs c on c.id = e.club_id where e.id = b.item_id))
             when 'place' then (select pl.name from public.places pl where pl.entry_id = b.key order by pl.name limit 1)
             else b.key
           end as name
    from best b
    where b.up > 0 or b.down > 0
  ) x
  -- Every reason line names its key.
  where x.name is not null
$$;
