-- Department: Schools and teams
-- Promise: Every coming game a local school or team plays is on its page.
-- From: school-search 07
--
-- 31 coming Events named a local school and landed on none of its activities on 2026-11-13 (Apollo's 8 adapted
-- floor hockey games among them), so its page never showed them. Read through public.school_feed, what a neighbour's
-- phone reads: a coming game (a sport and two teams, what a game card needs) that names a local school or team and
-- is not in that page's coming list. An Event that names no sport stays out: a parent meeting has no activity.

-- == check
with page as materialized (
  select t.id as school, (r ->> 'id')::uuid as event
  from public.teams t,
       lateral jsonb_array_elements(public.school_feed(t.uuid, 0) -> 'coming') r
  where t.local)
select t.id || ' ' || e.id as id
from public.teams t
join public.club_events e on t.id = any(e.team_ids)
where t.local
  and e.status = 'approved' and e.cancelled_at is null
  and e.sport is not null and cardinality(e.team_ids) = 2
  and e.event_date >= (now() at time zone 'America/Chicago')::date
  and not exists (select 1 from page p where p.school = t.id and p.event = e.id)

-- == bad example
-- Apollo's adapted floor hockey games of 2026-11-13 in small: a game in a sport the school lists no activity for.
insert into public.teams (id, name, short_name, local, school_name) values
  ('upper-school', 'Upper', 'Upper', true, 'Upper High School'),
  ('visitors', 'Visitors', 'Visitors', false, null);
insert into public.team_activities (team_id, name, kind, sort) values ('upper-school', 'Boys Basketball', 'sport', 1);
insert into public.club_events (status, title, sport, team_ids, event_date, start_time) values
  ('approved', 'Upper Girls Hockey vs Visitors', 'Girls Hockey', array['upper-school', 'visitors'],
   (now() at time zone 'America/Chicago')::date + 3, '6 PM');
