-- Department: Schools and teams
-- Promise: Every local school's and team's page has its logo, its colours and at least one activity.
-- From: school-feed 02
--
-- The school page is drawn from them (school-feed 02's mock: the school's colour fade, its name and logo, a chip for
-- each activity to star). A local school or team added without one opens as a grey page, no logo, or nothing to star.

-- == check
select t.id
from public.teams t
where t.local
  and (t.logo_url is null
       or (t.color is null and coalesce(cardinality(t.colors), 0) = 0)
       or not exists (select 1 from public.team_activities a where a.team_id = t.id))

-- == bad example (3 rows)
-- Three local teams, each added without one of the three. A fourth has all three and a team from elsewhere has
-- none: neither is listed.
insert into public.teams (id, name, short_name, local, logo_url, colors) values
  ('no-logo', 'No Logo', 'No Logo', true, null, '{#112233}'),
  ('no-colours', 'No Colours', 'No Colours', true, 'https://example.org/logo.png', null),
  ('no-activity', 'No Activity', 'No Activity', true, 'https://example.org/logo.png', '{#112233}'),
  ('whole', 'Whole', 'Whole', true, 'https://example.org/logo.png', '{#112233}'),
  ('visitors', 'Visitors', 'Visitors', false, null, null);
insert into public.team_activities (team_id, name, kind, sort) values
  ('no-logo', 'Baseball', 'sport', 1), ('no-colours', 'Baseball', 'sport', 1), ('whole', 'Baseball', 'sport', 1);
