-- Department: Schools and teams
-- Promise: A co-op team's game is on the page of every school that plays in the co-op.
-- From: school-search 08
--
-- On 2026-11-13 a co-op's games (St. Cloud's hockey, wrestling, gymnastics) showed only on the page of the school
-- whose calendar listed them: Tech's and Cathedral's hockey rows were empty while the co-op played every week.
-- Read through public.school_feed, what a neighbour's phone reads. A coming game that one school's page shows
-- under an activity that plays in a co-op (the co-op is a side of the game) must be on the page of every other
-- local school with an activity of the same sport, the same boys or girls, in the same co-op.

-- == check
with page as materialized (
  select t.id as school, (r ->> 'id')::uuid as event, (r ->> 'activity')::uuid as activity
  from public.teams t,
       lateral jsonb_array_elements(public.school_feed(t.uuid, 0) -> 'coming') r
  where t.local),
shown as (
  select distinct a.coop, a.sport_base, a.sport_gender, p.event
  from page p
  join public.team_activities a on a.id = p.activity
  join public.club_events e on e.id = p.event
  where a.coop = any(e.team_ids || coalesce(e.meet_teams, '{}')))
select m.team_id || ' ' || s.event as id
from shown s
join public.team_activities m
  on m.coop = s.coop and m.sport_base = s.sport_base and m.sport_gender is not distinct from s.sport_gender
join public.teams t on t.id = m.team_id and t.local
where not exists (select 1 from page p where p.school = m.team_id and p.event = s.event)

-- == bad example
-- Two schools play girls hockey in one co-op. The co-op's game names no boys or girls, and one of the schools also
-- has a hockey team of its own, which takes such a game: the game is on the first school's page and not the second's.
insert into public.teams (id, name, short_name, local, school_name) values
  ('upper-school', 'Upper', 'Upper', true, 'Upper High School'),
  ('river-school', 'River', 'River', true, 'River High School'),
  ('united', 'United', 'United', false, null),
  ('visitors', 'Visitors', 'Visitors', false, null);
insert into public.team_activities (team_id, name, kind, sort, coop) values
  ('upper-school', 'Girls Hockey', 'sport', 1, 'united'),
  ('river-school', 'Hockey', 'sport', 1, null),
  ('river-school', 'Girls Hockey', 'sport', 2, 'united');
insert into public.club_events (status, title, sport, team_ids, event_date, start_time) values
  ('approved', 'United Hockey vs Visitors', 'Hockey', array['united', 'visitors'],
   (now() at time zone 'America/Chicago')::date + 3, '6 PM');
