-- An activity's games, an activity's Events and a day's games read the kept pairs (BP app docs/plans/fast-reads,
-- ticket 07; Jesse's yes 2026-12-30). activity_games (a starred program's tab on the Friends tab) and activity_events
-- (an activity's row on its school's page) asked the slow check (fast-reads 01) of every Event in the Town to keep
-- one activity's. get_day_games (Search's Sports page) asked it of every activity its reader stars for every game
-- of the day, to put a followed game first. All three now look the pairs up in private.activity_events, which
-- 20261230172700_activity_events_kept.sql keeps right as Events and activities change. With these, no read calls the
-- check: private.activity_events_checked, the kept pairs' own fill, is the one function left that does.
--
-- Adds nothing: new bodies for three functions, each copied from the newest migration that makes it, each made with
-- `create or replace` so its grants stay.
--
--   public.activity_games    from 20261215200500_activity_games.sql. `games` is the activity's kept Events that are
--                            games. It runs as its owner, so it reads the table itself, as team_season does.
--   public.activity_events   from 20261026132204_activity_follow_lift.sql. The activity's kept Events to come. It
--                            runs as its owner too.
--   public.get_day_games     from 20261208193000_day_games_level.sql. `my_kept` is the kept Events of the activities
--                            the caller stars, read once a read through private.activity_events_of (it runs as its
--                            caller, as the Town feed does), and `followed` looks a game up in it. The games shown,
--                            their cards and their levels were never the check's: private.events_shown_to
--                            (fast-reads 04) and private.event_cards are as they were.
--
-- Measured on the story database (PGlite, M4 Air, 2026-12-30), 4,600 Events and 1,077 activities of 39 schools, each
-- function as it was and as it is side by side in one database, the median of 15 rounds (BP app
-- docs/plans/fast-reads/assets/07-before-after, town.txt):
--   an activity's games, 5 cards                 292.1 ms before (11.49 yardsticks), 7.0 ms after (0.28)
--   an activity's games, a club with none        306.1 ms before (11.09 yardsticks), 0.4 ms after (0.01)
--   an activity's Events, 19 rows                417.4 ms before (16.28 yardsticks), 2.0 ms after (0.08)
--   a day's 30 games, 45 activities starred      182.0 ms before (6.83 yardsticks), 19.9 ms after (0.74)
--   a day's 32 games, 20 activities starred      96.6 ms before (3.79 yardsticks), 19.5 ms after (0.76)
--   a day's 32 games, 6 whole schools followed   22.1 ms before (0.89 yardsticks), 22.1 ms after (0.89)
--   a day's 30 games, signed out                 21.4 ms before (0.73 yardsticks), 21.6 ms after (0.73)
-- Every row the same in the same place, every field: a day's games 15,545 of 15,545 rows over 81 days and eight
-- readers; an activity's games 1,485 of 1,485 over all 1,077 activities. An activity's Events: 4,723 of 4,723 with
-- every Event of a day at its own minute (apart.txt), and 4,325 of 4,723 as the Town stands. The other 398 are the one
-- thing that can differ: two Events of one activity on one day at one time. Both lists are ordered by day and time
-- alone, so the order never said which of the two comes first, or which is kept at the list's end (5 games, 20
-- Events); the read before this could give either too. 0 rows differ any other way. On the live database 7 pairs of
-- games share a school, a sport, a day and a time (read-only count, 2026-12-30). No tie-break is added here
-- (fast-reads 08 decides them in one place). The live database's times are fast-reads 09's.
--
-- Roll back: each body from the migration named beside it above.

-- From 20261215200500_activity_games.sql. `games` is the activity's kept Events that are games; nothing else changes.
create or replace function public.activity_games(p_activity uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with today as (select (now() at time zone 'America/Chicago')::date as d),
  games as (
    select e.id, e.event_date, e.start_time, e.event_date >= (select d from today) as coming
    from private.activity_events k
    join public.club_events e on e.id = k.event_id
    where k.activity_id = p_activity and e.status = 'approved' and e.cancelled_at is null
      and cardinality(e.team_ids) = 2 and e.sport is not null
  ),
  picked as (
    (select id, 0 as part, event_date, start_time from games where coming
     order by event_date, start_time limit 5)
    union all
    (select id, 1 as part, event_date, start_time from games where not coming
     order by event_date desc, start_time desc limit 5)
  ),
  ranked as (
    select id, row_number() over (order by part,
             case when part = 0 then event_date end, case when part = 0 then start_time end,
             case when part = 1 then event_date end desc, case when part = 1 then start_time end desc) as n
    from picked
  )
  select coalesce(jsonb_agg(ec.card order by r.n), '[]'::jsonb)
  from ranked r
  join private.event_cards(array(select id from ranked where n <= 5)) ec on ec.id = r.id
  where r.n <= 5
$$;

-- From 20261026132204_activity_follow_lift.sql. The activity's kept Events to come; nothing else changes.
create or replace function public.activity_events(p_activity uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(jsonb_agg(x order by x ->> 'date', x ->> 'time'), '[]'::jsonb)
  from (
    select jsonb_build_object('id', e.id, 'title', e.title, 'date', e.event_date, 'time', e.start_time,
                              'location', e.location) as x
    from private.activity_events k
    join public.club_events e on e.id = k.event_id
    where k.activity_id = p_activity and e.status = 'approved' and e.cancelled_at is null
      and e.event_date >= (now() at time zone 'America/Chicago')::date
    order by e.event_date, e.start_time
    limit 20
  ) y
$$;

-- From 20261208193000_day_games_level.sql. `my_kept` is new, and `followed` looks a starred activity's game up in it
-- where it asked the check; nothing else changes. It runs as its caller, who may not read the kept pairs' table, so it
-- asks private.activity_events_of, once a read, as the Town feed does.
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
  -- The kept Events of the activities the reader stars (fast-reads 07; private.activity_events).
  my_kept as materialized (
    select distinct k.event_id as id
    from private.activity_events_of(array(
      select a.id from public.town_follows f join public.team_activities a on a.id = f.target_id
      where f.follower_id = auth.uid() and f.target_type = 'activity')) k
  ),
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
