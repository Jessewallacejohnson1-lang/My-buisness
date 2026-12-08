-- North Junior High's "Future Problem Solving/Community Problem Solving" is cut off in its sheet's one-line row:
-- it takes the name South Junior High uses (Jesse, 2026-12-08, onboarding 63 Check-in 2).
update team_activities
   set name = 'Future Problem Solving'
 where team_id = 'north-junior-high'
   and name = 'Future Problem Solving/Community Problem Solving';
