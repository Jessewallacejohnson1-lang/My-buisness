-- St. Cloud Girls Hockey beat Roseau 4-0 on Dec 5 (the league's page, and Roseau's own schedule); the app held 1-4,
-- the boys' score of that day (BP app team-pages 14, Jesse's yes 2026-12-29). A game's final alert waits for a first
-- final, so none goes out again.
update public.club_events
set final_score = array[4, 0]
where id = 'ed195453-b6a4-4550-9010-4899ce8ae27d' and final_score = array[1, 4];
