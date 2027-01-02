-- A followed school's co-op games come first in a day's games, and a school's lists go by the clock (BP app
-- docs/plans/fast-reads, ticket 10; Jesse's yes 2026-12-30 and 2027-01-01).
--
-- 1. Search's Sports page puts a followed team's games first (get_day_games), but counted only the activities its reader
--    starred. A co-op is a team of its own, so a game of one never names the schools that share it: a school's follower
--    did not get theirs first, though the Event calendar and who may see an Event count them. On the live database 23
--    games to come on 11 days, 2 followers (read-only count, 2026-12-30). The rule now has one home:
--      private.my_activity_events   new. The kept Events of the activities the caller follows: each one starred, and
--                                   those of a whole school followed that play under another team's name. Runs as its
--                                   caller, through private.activity_events_of.
--      private.events_shown_to      from 20261231162825_school_visits.sql. Asks it, where it had the same
--                                   lines itself; its answer does not change.
--      public.get_day_games         from 20261230205110_activity_games_day_games_kept_pairs.sql. Asks it.
--    The reads that need more than the Events' ids (the activity's name, or the team it plays as) keep their own.
-- 2. A start time is text, and as text "10 AM" and "1 PM" come before "9 AM". Every order below goes by
--    private.start_minutes, as the school feed and the schedule already do; the rest of each order stays:
--      public.team_page, public.team_season, public.activity_games, public.activity_events
--                                   from 20261230215807_tied_events_fixed_order.sql
--      private.activities_next_build   from 20261230192734_school_page_reads_kept_pairs.sql (Search's day and time under
--                                   an activity; its copy is built again within 5 minutes)
--    Every start time on the live database is one start_minutes reads (2026-12-30). It costs about 0.03 ms a time, so
--    where a read sorted many, only the Events of the day or days in question have theirs read, or each different time
--    once. The story Town of 4,000 Events, before and after (PGlite, M4 Air, 2026-12-30, in yardsticks):
--      a school's page 0.15 and 0.18; an activity's games 0.29 and 0.31, its Events 0.04 and 0.07; a day's games 0.85
--      and 0.85; the build of every activity's next Event, which no one waits on, 0.71 and 1.43.
--
-- Adds one function; the rest are new bodies made with `create or replace`, so their grants stay.
-- Roll back: each body from the migration named beside it, then drop function private.my_activity_events().

create function private.my_activity_events()
returns setof uuid
language sql stable security invoker set search_path = '' as $$
  select distinct k.event_id
  from private.activity_events_of(array(
    select a.id from public.town_follows f join public.team_activities a on a.id = f.target_id
    where f.follower_id = auth.uid() and f.target_type = 'activity'
    union all
    select a.id from public.town_follows f join public.teams t on t.uuid = f.target_id
    join public.team_activities a on a.team_id = t.id
    where f.follower_id = auth.uid() and f.target_type = 'team'
      and (a.fielded_by is not null or a.coop is not null))) k
$$;
revoke execute on function private.my_activity_events() from public;
grant execute on function private.my_activity_events() to anon, authenticated;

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
  -- The Events of the school activities the caller follows (private.my_activity_events), looked up once a read and only
  -- when a middle school Event asks.
  my_kept as materialized (select k.id from private.my_activity_events() k(id))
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
      -- Middle school's games: only for those who picked it, follow it (its school or activity, its place, page or Group,
      -- the neighbour who posted it), or have a friend Going. A school visit (town-feed 109) the same, and for those who
      -- picked Families & kids or the level it is for. Asked only of the few that are, in this order: cheap first.
      and (not p_dated or not (y.young or e.school_visit) or x.mine
           or (y.young and 'middle_school' = any(me.interests))
           or (e.school_visit and ('families_kids' = any(me.interests)
                                   or me.interests && array(select l from unnest(x.tags) l where l in ('middle_school', 'high_school'))))
           or exists (select 1 from private.friends_going(array[e.id]))
           or exists (select 1 from public.town_follows f join public.teams t on t.uuid = f.target_id
                      where f.follower_id = auth.uid() and f.target_type = 'team'
                        and (t.id = any((array_append(coalesce(e.team_ids, '{}'), e.activity_team) || coalesce(e.meet_teams, '{}')))
                             -- A school visit names its school by its host or its place ("North Junior High School, St. Cloud").
                             or (e.school_visit and exists (
                                   select 1 from unnest(array[t.name, t.school_name] || t.aliases) n
                                   where lower(n) in (lower(e.source_name), lower(btrim(split_part(e.location, ',', 1))))))))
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

create or replace function public.get_day_games(p_day date default (now() at time zone 'America/Chicago')::date,
                                                p_now timestamptz default now())
returns table (card jsonb, level int)
language sql
stable
security invoker
set search_path = ''
as $$
  with day as (
    select array(
      select e.id from public.club_events e
      where e.status = 'approved' and e.kind = 'event' and e.event_date = p_day
        and cardinality(e.team_ids) = 2 and e.sport is not null
        and e.club_id is null
        and not coalesce(e.followers_only, false)
        and not coalesce(e.friends_only, false)
        and e.cancelled_at is null) as ids
  ),
  shown as (
    select s.id from day d, private.events_shown_to(d.ids, p_now) s(id)
    except
    select h.id from day d, private.events_hidden_by(d.ids) h(id)
  ),
  -- The Events of the school activities the reader follows, a followed school's co-ops too (private.my_activity_events).
  my_kept as materialized (select k.id from private.my_activity_events() k(id)),
  -- A team, or an activity, the reader follows: as calendar_games_out asks it.
  followed as (
    select e.id
    from public.club_events e
    where e.id in (select s.id from shown s)
      and (exists (select 1 from public.town_follows f join public.teams t on t.uuid = f.target_id
                   where f.follower_id = auth.uid() and f.target_type = 'team'
                     and t.id = any(array_append(e.team_ids, e.activity_team)))
           or e.id in (select k.id from my_kept k))
  )
  select ec.card, lv.level
  from private.event_cards(array(select s.id from shown s)) ec
  join public.club_events e on e.id = ec.id
  cross join lateral (select case when 'middle_school' = any(e.interests) then 3
                                  when 'high_school' = any(e.interests) then 2
                                  else 1 end as level) lv
  order by lv.level,
           ec.id in (select f.id from followed f) desc,
           private.start_minutes(e.start_time) nulls last, e.title, e.id
$$;

CREATE OR REPLACE FUNCTION public.team_page(p_team uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  with t as (select * from public.teams where uuid = p_team and local),
  acts as materialized (
    select a, a.id, a.sort
    from t join public.team_activities a on a.team_id = t.id),
  -- Each activity's kept Events from yesterday on (the events card's Yesterday, school-search 06).
  found as materialized (
    select a.id as activity, a.sort, (a.a).name as activity_name, e.id, e.title, e.event_date, e.start_time,
           e.location, e.sport
    from acts a
    join private.activity_events k on k.activity_id = a.id
    join public.club_events e on e.id = k.event_id
    where e.status = 'approved' and e.cancelled_at is null
      and e.event_date >= (now() at time zone 'America/Chicago')::date - 1),
  -- Each different start time read once, not once an Event (fast-reads 10): a school has hundreds of Events and a few
  -- dozen times.
  clock as materialized (
    select x.start_time, private.start_minutes(x.start_time) as mins
    from (select distinct f.start_time from found f) x),
  hits as materialized (
    select f.*, c.mins from found f left join clock c on c.start_time = f.start_time)
  select jsonb_build_object(
    'id', t.uuid, 'name', coalesce(t.school_name, t.name), 'short', t.short_name, 'logo', t.logo_url,
    'colors', t.colors,
    'games', coalesce((
      -- Two at one day and time: by title, then id, in the 5 kept and in their order (fast-reads 08).
      select jsonb_agg(g order by g ->> 'date', private.start_minutes(g ->> 'time'), x.title, x.id)
      from (
        select jsonb_build_object('id', e.id, 'sport', e.sport, 'date', e.event_date,
                                  'time', e.start_time, 'location', e.location,
                                  'other', coalesce(o.short_name, o.name,
                                                    e.team_ids[case when e.team_ids[1] = t.id then 2 else 1 end])) as g,
               e.title, e.id
        -- Only the games of the days the first 5 fall on have their time read (fast-reads 10).
        from (select c.* from public.club_events c
              where t.id = any(c.team_ids) and c.status = 'approved' and c.cancelled_at is null
                and not c.followers_only
                and c.event_date >= (now() at time zone 'America/Chicago')::date
              order by c.event_date fetch first 5 rows with ties) e
        left join public.teams o on o.id = e.team_ids[case when e.team_ids[1] = t.id then 2 else 1 end]
        order by e.event_date, private.start_minutes(e.start_time), e.title, e.id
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
                 -- Two at one level, day and time: by title, then id (fast-reads 08).
                 order by private.below_varsity(h.sport), h.event_date, h.mins, h.title, h.id
                 limit 1)) order by a.sort)
      from acts a), '[]'::jsonb),
    'events', coalesce((
      select jsonb_agg(jsonb_build_object('id', h.id, 'title', h.title, 'date', h.event_date, 'time', h.start_time,
                                          'location', h.location, 'activity', h.activity)
                       -- Two at one day, time and place in the list: by title, then id. An Event of two
                       -- activities at one place there is named by the first by name, then id, as the school
                       -- feed names it (fast-reads 08).
                       order by h.event_date, h.mins, h.sort, h.title, h.id)
      from (select distinct on (id) * from hits order by id, sort, activity_name, activity) h), '[]'::jsonb))
  from t
$function$;

create or replace function public.team_season(p_activity uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with a as (
    select a.*, coalesce(a.fielded_by, a.team_id) as owner,
           coalesce(private.sport_gender(a.name),
                    case a.team_id when 'saint-johns' then 'boys' when 'saint-benedict' then 'girls' end) as gender
    from public.team_activities a where a.id = p_activity
  ),
  t as (select t.* from public.teams t join a on t.id = a.team_id),
  s as (select s.* from public.team_seasons s join a on s.activity_id = a.id order by s.read_at desc limit 1),
  -- The activity's own Events, its co-op's included (a JV or a C-squad's "Basketball · JV" aside).
  ev as (
    select e.id, e.title, e.event_date, e.start_time, e.occasion, e.final_score, e.team_ids,
           coalesce(array_position(e.team_ids, a.owner), array_position(e.team_ids, a.coop)) as side,
           (select k from unnest(e.team_ids) k
            where k is distinct from a.owner and k is distinct from a.coop limit 1) as other_id
    from a join private.activity_events k on k.activity_id = a.id
    join public.club_events e on e.id = k.event_id
    where e.status = 'approved' and e.cancelled_at is null and coalesce(e.sport, '') not like '%·%'
  ),
  -- Its games: two teams, one of them its own, the other no tournament the league lists as a team ("Kiffmeyer
  -- Duels", "Dual": team-pages 11, that Event is its meet row's).
  g as (
    select ev.* from ev, a
    where cardinality(ev.team_ids) = 2 and (a.owner = any(ev.team_ids) or a.coop = any(ev.team_ids))
      and coalesce(ev.other_id, '') !~ '(^|-)(duels?|dual|invite|invitational|tournament|classic)(-|$)'
  ),
  last_read as (select max((x ->> 'date')::date) as d from s, jsonb_array_elements(s.games) x),
  -- A meet sport's games carry a kind (team-pages 04): a dual ("dual", decimals kept) or a meet of many teams
  -- ("meet", its place). They go out apart, as `meets`, so a build before 04 never meets a decimal or a place.
  tagged as (select x from s, jsonb_array_elements(s.games) x where x ? 'kind'),
  -- Our finals that count: every one when no season was read; past the last game read for a live college.
  ours as (
    select g.*, g.final_score[g.side] as us, g.final_score[3 - g.side] as them
    from g
    where g.final_score is not null and cardinality(g.final_score) = 2
      and ((not exists (select 1 from s)
            -- This season only: from August 1 of the school year (a fall, winter or spring team alike).
            and g.event_date >= make_date(extract(year from (now() at time zone 'America/Chicago')::date
                                                  - interval '7 months')::int, 8, 1))
           or ((select live from s) and g.event_date > coalesce((select d from last_read), '1900-01-01')))
  ),
  results as (
    select (x ->> 'date')::date as d, x ->> 'opponent' as other_name, x ->> 'team_id' as other_id,
           (x ->> 'home')::boolean as home, (x ->> 'us')::int as us, (x ->> 'them')::int as them,
           x ->> 'round' as round
    from s, jsonb_array_elements(s.games) x
    where not x ? 'kind'
    union all
    select o.event_date, null, o.other_id, o.side = 1, o.us, o.them, o.occasion from ours o
  ),
  -- The source's own games for the schedule: a game sport's, and a meet sport's duals (gymnastics' decimals kept).
  sg as (
    select (x ->> 'date')::date as d, x ->> 'team_id' as other_id, x ->> 'opponent' as other_name,
           (x ->> 'home')::boolean as home, (x ->> 'us')::numeric as us, (x ->> 'them')::numeric as them
    from s, jsonb_array_elements(s.games) x
    where coalesce(x ->> 'kind', 'dual') = 'dual'
  ),
  -- Its meets of many teams (team-pages 11), the ones to come too: a meet over two days is one row from its first.
  mt as (
    select coalesce((x ->> 'start')::date, (x ->> 'date')::date) as d, (x ->> 'date')::date as last,
           x ->> 'name' as name, x ->> 'round' as round, (x ->> 'place')::int as place, (x ->> 'of')::int as "of",
           x ->> 'score' as score, x ->> 'time' as time
    from s, jsonb_array_elements(s.games) x
    where x ->> 'kind' = 'meet'
  ),
  today as (select (now() at time zone 'America/Chicago')::date as d),
  -- Every game: our Events (a final's score, else the source's for that day and team), then the source's games
  -- that match no Event.
  sched as (
    select g.id, g.event_date as d, g.start_time as time, g.side = 1 as home, g.other_id, null::text as other_name,
           coalesce(case when cardinality(g.final_score) = 2 then g.final_score[g.side] end, m.us) as us,
           coalesce(case when cardinality(g.final_score) = 2 then g.final_score[3 - g.side] end, m.them) as them,
           g.title
    from g left join lateral (
      select sg.us, sg.them from sg
      where sg.d = g.event_date and (sg.other_id is null or sg.other_id = g.other_id) limit 1) m on true
    union all
    select null, sg.d, null, sg.home, sg.other_id, sg.other_name, sg.us, sg.them, null
    from sg
    where not exists (select 1 from g where g.event_date = sg.d and (sg.other_id is null or sg.other_id = g.other_id))
  ),
  -- Each meet with the Event the app has for it, on one of its days and not a game: the Event of its own name, else
  -- one that names no meet when this is the only meet that day (two meets on one day never share an Event).
  meet_rows as (
    select mt.*, (select ev.id from ev
                  where ev.event_date between mt.d and mt.last and ev.id not in (select g.id from g)
                    and (lower(ev.title) = lower(mt.name)
                         or (not exists (select 1 from mt m2 where lower(m2.name) = lower(ev.title))
                             and (select count(*) from mt m2 where ev.event_date between m2.d and m2.last) = 1))
                  -- Two that fit alike on one day: by title, then id (fast-reads 08).
                  order by lower(ev.title) = lower(mt.name) desc, ev.event_date, ev.title, ev.id limit 1) as id
    from mt
  ),
  played as (select max(d) as d from (select d, us from sched union all select d, place from meet_rows) x
              where d < (select d from today) or us is not null),
  shown as (
    select w.* from sched w, played p
    where w.d >= coalesce(make_date(extract(year from p.d - interval '7 months')::int, 8, 1), (select d from today))
  ),
  shown_meets as (
    select m.* from meet_rows m, played p
    where m.d >= coalesce(make_date(extract(year from p.d - interval '7 months')::int, 8, 1), (select d from today))
  ),
  photos as (
    select distinct on (p.url) p.url, p.credit, p.kind, p.added_at
    from public.place_photos p, t, a
    where p.status = 'live'
      and ((p.kind = 'action' and p.entry_id = 'team-' || t.id
            and private.event_subject(null, a.name, null) = any(p.subjects))
        or (p.kind = 'scene' and p.entry_id = any(t.photo_entries)
            and private.event_subject(null, a.name, null) = any(p.subjects))
        or (p.kind = 'event' and p.event_id in (select g.id from g))
        -- A photo of this one activity (its subjects hold 'activity-<id>'): a club whose name gives only the
        -- general subject (Robotics, Yearbook), or one a school-wide scene would misfit (Brass Choir).
        or (p.kind = 'scene' and 'activity-' || a.id::text = any(p.subjects)))
      and (a.gender is null or not (p.subjects && array['boys', 'girls']) or a.gender = any(p.subjects))
  )
  select jsonb_build_object(
    'activity', jsonb_build_object('id', a.id, 'name', a.name),
    'team', jsonb_build_object('id', t.uuid, 'slug', t.id, 'name', coalesce(t.school_name, t.name),
                               'short', t.short_name, 'logo', t.logo_url, 'colors', t.colors),
    'photos', (select coalesce(jsonb_agg(jsonb_build_object('url', x.url, 'credit', x.credit)
                                         order by x.kind = 'action' desc, x.added_at desc), '[]')
               from (select * from photos order by kind = 'action' desc, added_at desc limit 8) x),
    'season', (select jsonb_build_object(
                 'season', s.season,
                 'wins', s.wins + (select count(*) from ours where us > them),
                 'losses', s.losses + (select count(*) from ours where us < them),
                 'ties', s.ties + (select count(*) from ours where us = them),
                 'conf', s.conf_name, 'conf_wins', s.conf_wins, 'conf_losses', s.conf_losses, 'conf_ties', s.conf_ties,
                 'points_for', (select sum(us) from results), 'points_against', (select sum(them) from results),
                 'source', s.source_url)
               from s
               -- A meet team with no duals has no record: a build before 04 shows "No games yet", not 0-0.
               where s.wins + s.losses + s.ties + (select count(*) from ours) > 0 or s.scoring is null),
    'scoring', (select s.scoring from s),
    -- A meet sport always sends its list, empty before its first meet, so a build before ticket 10 still says
    -- "Next meet"; a game sport sends none.
    'meets', (select coalesce((select jsonb_agg(m.x || jsonb_build_object('logo', o.logo_url,
                                                                         'other', coalesce(o.short_name, m.x ->> 'opponent'))
                                                order by m.x ->> 'date' desc)
                               from tagged m left join public.teams o on o.id = m.x ->> 'team_id'), '[]')
              from s where s.scoring is not null),
    'next', (select jsonb_build_object('id', g.id, 'date', g.event_date, 'time', g.start_time,
                                       'occasion', g.occasion, 'home', g.side = 1,
                                       'other', jsonb_build_object('name', coalesce(o.short_name, o.name, g.other_id),
                                                                   'logo', o.logo_url),
                                       'card', (select ec.card from private.event_cards(array[g.id]) ec))
             from g left join public.teams o on o.id = g.other_id
             where g.final_score is null and g.event_date >= (now() at time zone 'America/Chicago')::date
             -- Two at one day and time: by title, then id (fast-reads 08).
             order by g.event_date, private.start_minutes(g.start_time), g.title, g.id limit 1),
    'results', (select coalesce(jsonb_agg(jsonb_build_object(
                    'date', r.d, 'other', coalesce(o.short_name, r.other_name, o.name, r.other_id),
                    'logo', o.logo_url, 'home', r.home, 'us', r.us, 'them', r.them, 'round', r.round)
                  order by r.d desc), '[]')
                from results r left join public.teams o on o.id = r.other_id),
    -- Every sport's season (team-pages 11): a game ("dual" for a meet sport's), else a meet of many teams (its name,
    -- round, place of how many and score; "end" its last day when it runs two).
    -- Two rows at one day and time: by the Event's title (a meet's name), then its id (fast-reads 08).
    'schedule', (select coalesce(jsonb_agg(r.row order by r.d, private.start_minutes(r.time) nulls first,
                                           r.title, r.id), '[]')
                 from (
                   select w.d, w.time, w.title, w.id, jsonb_build_object(
                     'id', w.id, 'date', w.d, 'time', w.time, 'home', w.home,
                     'kind', case when (select s.scoring from s) is not null then 'dual' end,
                     'other', jsonb_build_object('name', coalesce(o.short_name, w.other_name, o.name, w.other_id),
                                                 'logo', o.logo_url),
                     'us', w.us, 'them', w.them, 'card', ec.card) as row
                   from shown w left join public.teams o on o.id = w.other_id
                   left join private.event_cards(array(select x.id from shown x where x.id is not null)) ec
                     on ec.id = w.id
                   union all
                   select m.d, m.time, m.name, m.id, jsonb_build_object(
                     'id', m.id, 'date', m.d, 'end', case when m.last > m.d then m.last end, 'time', m.time,
                     'kind', 'meet', 'name', m.name, 'round', m.round, 'place', m.place, 'of', m."of",
                     'score', m.score, 'card', ec.card)
                   from shown_meets m
                   left join private.event_cards(array(select x.id from shown_meets x where x.id is not null)) ec
                     on ec.id = m.id
                 ) r),
    'tabs', coalesce((select s.tabs from s), '[]'),
    'players', (select coalesce(jsonb_agg(jsonb_build_object('uni', p.uni, 'name', p.name, 'pos', p.pos,
                                                             'stats', p.stats) order by p.name), '[]')
                from public.player_season_stats p, s
                where p.activity_id = a.id and p.season = s.season and not p.hidden))
  from a, t
$$;

create or replace function public.activity_games(p_activity uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with today as (select (now() at time zone 'America/Chicago')::date as d),
  games as (
    select e.id, e.title, e.event_date, e.start_time, e.event_date >= (select d from today) as coming
    from private.activity_events k
    join public.club_events e on e.id = k.event_id
    where k.activity_id = p_activity and e.status = 'approved' and e.cancelled_at is null
      and cardinality(e.team_ids) = 2 and e.sport is not null
  ),
  -- The days the first 5 of each part fall on, whole: only these games have their time read (fast-reads 10).
  picked as (
    select x.id, x.title, x.part, x.event_date, private.start_minutes(x.start_time) as mins
    from ((select id, title, 0 as part, event_date, start_time from games where coming
           order by event_date fetch first 5 rows with ties)
          union all
          (select id, title, 1 as part, event_date, start_time from games where not coming
           order by event_date desc fetch first 5 rows with ties)) x
  ),
  -- Two at one day and time: by title, then id (fast-reads 08).
  ranked as (
    select id, row_number() over (order by part,
             case when part = 0 then event_date end, case when part = 0 then mins end,
             case when part = 1 then event_date end desc, case when part = 1 then mins end desc,
             title, id) as n
    from picked
  )
  select coalesce(jsonb_agg(ec.card order by r.n), '[]'::jsonb)
  from ranked r
  join private.event_cards(array(select id from ranked where n <= 5)) ec on ec.id = r.id
  where r.n <= 5
$$;

create or replace function public.activity_events(p_activity uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  -- Two at one day and time: by title, then id, in the 20 kept and in their order (fast-reads 08).
  select coalesce(jsonb_agg(y.x order by y.event_date, y.mins, y.title, y.id), '[]'::jsonb)
  from (
    select jsonb_build_object('id', e.id, 'title', e.title, 'date', e.event_date, 'time', e.start_time,
                              'location', e.location) as x,
           e.event_date, private.start_minutes(e.start_time) as mins, e.title, e.id
    from private.activity_events k
    join public.club_events e on e.id = k.event_id
    where k.activity_id = p_activity and e.status = 'approved' and e.cancelled_at is null
      and e.event_date >= (now() at time zone 'America/Chicago')::date
    order by e.event_date, mins, e.title, e.id
    limit 20
  ) y
$$;

CREATE OR REPLACE FUNCTION private.activities_next_build(p_teams text[])
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
  -- p_teams' activities in the order the build always gave them, each with the first of its kept Events to come:
  -- varsity first (team-pages 05), then soonest.
  select coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'date', n.event_date, 'time', n.start_time) order by a.id), '[]'::jsonb)
  from public.team_activities a
  join public.teams t on t.id = a.team_id and t.local
  cross join lateral (
    -- Only the Events of that first day have their time read (fast-reads 10): this build reads every activity's.
    select d.event_date, d.start_time
    from (select e.event_date, e.start_time
          from private.activity_events k
          join public.club_events e on e.id = k.event_id
          where k.activity_id = a.id
            and e.status = 'approved' and e.cancelled_at is null
            and e.event_date >= (now() at time zone 'America/Chicago')::date
          order by private.below_varsity(e.sport), e.event_date
          fetch first 1 row with ties) d
    order by private.start_minutes(d.start_time)
    limit 1) n
  where a.team_id = any(p_teams)
$function$;
