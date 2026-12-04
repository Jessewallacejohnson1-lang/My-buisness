-- The bizops staff console's read-only login can't log in any more (BP app data-audit 06, SEC-03; Jesse, 2026-12-01).
-- Its row rules give it every neighbour's birthday, gender and Going list, the Postgres door it used is open to every
-- address, and the console has been unused since Aug 10. Its rules and grants stay, so `alter role bizops_ro login`
-- (and a new password) brings it back.
alter role bizops_ro nologin;
