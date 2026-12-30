-- Department: Schools and teams
-- Promise: The Events kept for each school activity are exactly the Events that belong to it.
-- From: fast-reads 01
--
-- Since fast-reads 01 a Team page's season looks its Events up in private.activity_events and no longer asks
-- public.activity_has_event of every Event in the Town. The table is kept right when an Event or an activity
-- changes; a pair it lacks is a game missing from a Team page, and a pair the check refuses is a game on the wrong
-- one. A row is "missing <activity> <Event>" or "extra <activity> <Event>".
--
-- A third row, "stale <activity>": the activity's stored sport_base or sport_gender is not what private.sport_base or
-- private.sport_gender now says of its name. The check and the fill both read the stored columns, so both sides
-- above would be wrong the same way and list nothing. It means a migration remade one of the two functions and did
-- not refresh the rows (`update public.team_activities set name = name;`, then
-- `select private.activity_events_keep();`).
--
-- When it lists a missing or extra row: `select private.activity_events_keep();` works every pair out again and
-- writes only the rows that differ, and this check then lists nothing (a migration of that one line;
-- supabase/README.md, "Which Events are an activity's"). One cause is known and rare: an activity changed in the same
-- instant an Event is added can miss that Event's pair. A row that comes back after the repair is a fault in the
-- upkeep, and a ticket.
--
-- Cheap enough for each night: the check is asked only of likely pairs (private.activity_events_checked: an Event
-- that names the activity's team), and then of each pair the table holds that was not among them.

-- == check
with want as materialized (
  select c.activity_id, c.event_id from private.activity_events_checked() c),
-- Kept apart so the check is asked of these alone, not of every pair the table holds.
unsure as materialized (
  select k.activity_id, k.event_id
  from private.activity_events k
  where not exists (select 1 from want w where w.activity_id = k.activity_id and w.event_id = k.event_id))
select 'missing ' || w.activity_id || ' ' || w.event_id as id
from want w
where not exists (select 1 from private.activity_events k
                  where k.activity_id = w.activity_id and k.event_id = w.event_id)
union all
select 'extra ' || u.activity_id || ' ' || u.event_id
from unsure u
join public.team_activities a on a.id = u.activity_id
join public.club_events e on e.id = u.event_id
where public.activity_has_event(a, e) is not true
union all
select 'stale ' || a.id
from public.team_activities a
where (a.sport_base, a.sport_gender) is distinct from (private.sport_base(a.name), private.sport_gender(a.name))

-- == bad example (2 rows)
-- A school's boys and girls basketball games, each kept under its own team as it is added. Then the girls game is
-- taken from the girls team (a missing pair) and the boys game is put under the girls team (an extra pair). The boys
-- game under the boys team stays right and is not listed.
insert into public.teams (id, name, short_name, local, school_name) values
  ('upper-school', 'Upper', 'Upper', true, 'Upper High School'),
  ('visitors', 'Visitors', 'Visitors', false, null);
insert into public.team_activities (id, team_id, name, kind, sort) values
  ('00000000-0000-0000-0000-0000000000b1', 'upper-school', 'Boys Basketball', 'sport', 1),
  ('00000000-0000-0000-0000-0000000000b2', 'upper-school', 'Girls Basketball', 'sport', 2);
insert into public.club_events (id, status, title, sport, team_ids, event_date, start_time) values
  ('00000000-0000-0000-0000-0000000000e1', 'approved', 'Upper Boys Basketball vs Visitors', 'Boys Basketball',
   array['upper-school', 'visitors'], (now() at time zone 'America/Chicago')::date + 3, '6 PM'),
  ('00000000-0000-0000-0000-0000000000e2', 'approved', 'Upper Girls Basketball vs Visitors', 'Girls Basketball',
   array['upper-school', 'visitors'], (now() at time zone 'America/Chicago')::date + 3, '7:30 PM');
delete from private.activity_events
where activity_id = '00000000-0000-0000-0000-0000000000b2' and event_id = '00000000-0000-0000-0000-0000000000e2';
insert into private.activity_events (activity_id, event_id) values
  ('00000000-0000-0000-0000-0000000000b2', '00000000-0000-0000-0000-0000000000e1');
