-- Department: Schools and teams
-- Promise: A school page shows only games its own school or its co-op plays in.
-- From: school-feed 08
--
-- Kennedy's page (preschool to grade 8) showed 50 high school games on 2026-12-28, and three other pages 16 games
-- between two other schools. Read through public.school_feed, what a neighbour's phone reads: each row of each local
-- page, coming and past. A row breaks it when neither the school nor a co-op one of its own teams plays in is a side
-- of the Event. The sides are school-feed 08's: a game that names two teams is theirs alone, whoever's calendar
-- listed it. A borrowed team's co-op (a row with fielded_by, as Kennedy's were) is not the school's own.

-- == check
with page as materialized (
  select t.id as school, (r ->> 'id')::uuid as event
  from public.teams t,
       lateral public.school_feed(t.uuid, 0) f,
       lateral jsonb_array_elements((f -> 'coming') || (f -> 'past')) r
  where t.local)
select p.school || ' ' || p.event as id
from page p join public.club_events e on e.id = p.event
where not exists (
  select 1
  from unnest(case when cardinality(e.team_ids) >= 2 then e.team_ids
                   else array_append(coalesce(e.team_ids, '{}'), e.activity_team) end
              || coalesce(e.meet_teams, '{}')) side
  where side = p.school
     or side in (select a.coop from public.team_activities a where a.team_id = p.school and a.fielded_by is null))

-- == bad example
-- Kennedy's rows of 2026-12-28 in small: a school that lists another school's team, and that team's game. The
-- database refuses such a row now (team_activities_own_teams_only), so the example takes that check away first.
alter table public.team_activities drop constraint team_activities_own_teams_only;
insert into public.teams (id, name, short_name, local, school_name) values
  ('lower-school', 'Lower School', 'Lower', true, 'Lower Community School'),
  ('upper-school', 'Upper', 'Upper', true, 'Upper High School'),
  ('visitors', 'Visitors', 'Visitors', false, null);
insert into public.team_activities (team_id, name, kind, fielded_by, sort) values
  ('upper-school', 'Wrestling', 'sport', null, 1),
  ('lower-school', 'Wrestling 7-12', 'sport', 'upper-school', 1);
insert into public.club_events (status, title, sport, team_ids, event_date, start_time) values
  ('approved', 'Upper Wrestling vs Visitors', 'Wrestling', array['upper-school', 'visitors'],
   (now() at time zone 'America/Chicago')::date + 3, '6 PM');
