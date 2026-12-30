-- Department: Schools and teams
-- Promise: A player below college shows as a first initial and a last name, never a full first name.
-- From: team-pages 03
--
-- Jesse, 2026-12-07: "Kids' names: first initial and last name". The morning's reader shortens each name as it
-- writes it (team_seasons.py); this reads what is stored and shown. A college is a school whose name says College or
-- University; every other team's players, a team with no school name too, must read like "P. Remer". Ids only: the
-- check never gives a name back.

-- == check
select p.id
from public.player_season_stats p
join public.teams t on t.id = p.team_id
where not p.hidden
  and coalesce(t.school_name, '') !~* '\m(college|university)\M'
  and p.name !~ '^[[:upper:]]\. \S'

-- == bad example (2 rows)
-- A high school player and a town team's player stored with a full first name. Beside them, not listed: a kid
-- stored the right way, a kid taken off the page, and a college player, whose full name is right.
insert into public.teams (id, name, short_name, local, school_name) values
  ('upper-school', 'Upper', 'Upper', true, 'Upper High School'),
  ('town-nine', 'Town Nine', 'Nine', true, null),
  ('hill-college', 'Hill', 'Hill', true, 'College of the Hill');
insert into public.team_activities (id, team_id, name, kind, sort) values
  ('00000000-0000-0000-0000-0000000000a1', 'upper-school', 'Football', 'sport', 1),
  ('00000000-0000-0000-0000-0000000000a2', 'town-nine', 'Baseball', 'sport', 1),
  ('00000000-0000-0000-0000-0000000000a3', 'hill-college', 'Football', 'sport', 1);
insert into public.player_season_stats (team_id, activity_id, season, name, pkey, hidden, stats, source_url) values
  ('upper-school', '00000000-0000-0000-0000-0000000000a1', '2026', 'Sam Example', 'a', false, '{}', 'https://example.org/stats'),
  ('town-nine', '00000000-0000-0000-0000-0000000000a2', '2026', 'Lee Example', 'b', false, '{}', 'https://example.org/stats'),
  ('upper-school', '00000000-0000-0000-0000-0000000000a1', '2026', 'S. Example', 'c', false, '{}', 'https://example.org/stats'),
  ('upper-school', '00000000-0000-0000-0000-0000000000a1', '2026', 'Kit Example', 'd', true, '{}', 'https://example.org/stats'),
  ('hill-college', '00000000-0000-0000-0000-0000000000a3', '2026', 'Pat Example', 'e', false, '{}', 'https://example.org/stats');
