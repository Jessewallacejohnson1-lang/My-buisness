-- North and South Junior High (District 742, grades 6-8) become two of the Town's schools (BP app onboarding 63; Jesse,
-- 2026-12-07: "I would add North Junior High and South", then "Yes, I agree" to the plan): circles of their own on the
-- Schools step, after Apollo and Tech, in Edit Profile's Middle school row and on Search's Schools row, each with its
-- own activities. Both rows were already here as opponents in Kennedy's, Sartell's and Sauk Rapids-Rice's games.
-- `local` lets them and their activities be followed (`private.followable`), opens their school page, and puts them in
-- the schools reads. A game between two Town schools leads with its home side (game-card 12): 9 upcoming games at North
-- or South, 2 of Kennedy's.
-- Nicknames from their own sites ("Home of the Eagles", "Home of the Tigers"); colours read off their logos (picked).

update public.teams
   set local = true, school_name = 'North Junior High School', nickname = 'Eagles',
       colors = array['#C02020', '#242454']
 where id = 'north-junior-high';

update public.teams
   set local = true, school_name = 'South Junior High School', nickname = 'Tigers',
       colors = array['#0C0C0C', '#D8600C']
 where id = 'south-junior-high';

-- Each one's activities as its own pages list them (BP app school-activities 09, assets/09-levels/apollo.md and
-- tech.md, each with its source): North 31, South 29, in the lists' order.
insert into public.team_activities (team_id, name, kind, sort) values
  ('north-junior-high', 'Boys Soccer 6-8', 'sport', 1),
  ('north-junior-high', 'Girls Soccer 6-8', 'sport', 2),
  ('north-junior-high', 'Football 7-8', 'sport', 3),
  ('north-junior-high', 'Volleyball 6-8 (girls)', 'sport', 4),
  ('north-junior-high', 'Girls Basketball 6-8', 'sport', 5),
  ('north-junior-high', 'Boys Basketball 6-8', 'sport', 6),
  ('north-junior-high', 'Baseball 6-8', 'sport', 7),
  ('north-junior-high', 'Softball 6-8', 'sport', 8),
  ('north-junior-high', 'Boys Track & Field 6-8', 'sport', 9),
  ('north-junior-high', 'Girls Track & Field 6-8', 'sport', 10),
  ('north-junior-high', 'Fitness Training (boys and girls)', 'sport', 11),
  ('north-junior-high', 'Art Club', 'arts', 12),
  ('north-junior-high', 'Fall Play', 'arts', 13),
  ('north-junior-high', 'Spring Musical', 'arts', 14),
  ('north-junior-high', 'Band', 'arts', 15),
  ('north-junior-high', 'Orchestra', 'arts', 16),
  ('north-junior-high', 'Choir', 'arts', 17),
  ('north-junior-high', 'Chamber Orchestra', 'arts', 18),
  ('north-junior-high', 'Future Problem Solving/Community Problem Solving', 'club', 19),
  ('north-junior-high', 'Knowledge Bowl', 'club', 20),
  ('north-junior-high', 'Vex Robotics', 'club', 21),
  ('north-junior-high', 'Speech', 'club', 22),
  ('north-junior-high', 'Student Council', 'club', 23),
  ('north-junior-high', 'WE ACT', 'club', 24),
  ('north-junior-high', 'Geography Bee', 'club', 25),
  ('north-junior-high', 'Spelling Bee', 'club', 26),
  ('north-junior-high', 'United States Academic Triathlon', 'club', 27),
  ('north-junior-high', 'Yearbook', 'club', 28),
  ('north-junior-high', 'FAB (Friends Against Bullying)', 'club', 29),
  ('north-junior-high', 'Gender & Sexuality Alliance', 'club', 30),
  ('north-junior-high', 'WEB (Where Everyone Belongs)', 'club', 31),
  ('south-junior-high', 'Boys Soccer 6-8', 'sport', 1),
  ('south-junior-high', 'Girls Soccer 6-8', 'sport', 2),
  ('south-junior-high', 'Football 7-8', 'sport', 3),
  ('south-junior-high', 'Volleyball 6-8 (girls)', 'sport', 4),
  ('south-junior-high', 'Girls Basketball 6-8', 'sport', 5),
  ('south-junior-high', 'Boys Basketball 6-8', 'sport', 6),
  ('south-junior-high', 'Baseball 6-8', 'sport', 7),
  ('south-junior-high', 'Softball 6-8', 'sport', 8),
  ('south-junior-high', 'Boys Track & Field 6-8', 'sport', 9),
  ('south-junior-high', 'Girls Track & Field 6-8', 'sport', 10),
  ('south-junior-high', 'Art Club', 'arts', 11),
  ('south-junior-high', 'Theater', 'arts', 12),
  ('south-junior-high', 'Band', 'arts', 13),
  ('south-junior-high', 'Choir', 'arts', 14),
  ('south-junior-high', 'Orchestra', 'arts', 15),
  ('south-junior-high', 'Chamber Orchestra', 'arts', 16),
  ('south-junior-high', 'Chamber Choir', 'arts', 17),
  ('south-junior-high', 'Jazz Band', 'arts', 18),
  ('south-junior-high', 'Knowledge Bowl', 'club', 19),
  ('south-junior-high', 'Speech', 'club', 20),
  ('south-junior-high', 'Vex Robotics', 'club', 21),
  ('south-junior-high', 'Yearbook', 'club', 22),
  ('south-junior-high', 'GSA', 'club', 23),
  ('south-junior-high', 'WE ACT', 'club', 24),
  ('south-junior-high', 'WEB (Where Everyone Belongs)', 'club', 25),
  ('south-junior-high', 'Spelling Bee', 'club', 26),
  ('south-junior-high', 'Future Problem Solving', 'club', 27),
  ('south-junior-high', 'Geography Bee', 'club', 28),
  ('south-junior-high', 'Student Council', 'club', 29)
on conflict (team_id, name) do nothing;
