-- Data audit 2026-11-29: take-outs two separate agent checks agreed on (Jesse's standing yes).

-- Married Couples Retreat on Feb 26 is not real: the Guesthouse lists it only Feb 12-14; Feb 26 is the
-- Lenten Retreat. Kept: 90907d53 (Married Couples, Feb 12) and 5bbb8a77 (Lenten Retreat, Feb 26).
update public.club_events set status = 'rejected', review_reason = 'wrong_when'
where id = 'f54df0af-02e8-4939-a5ad-c4906e4ac4d7';

-- Sections One Act Play, Jan 30, listed twice by Sauk Rapids-Rice. Kept: ce195c99 (9 AM, Performing Arts Center).
update public.club_events set status = 'rejected', review_reason = 'other'
where id = 'f213dda6-e8c5-44cf-9a31-e5ba7178497b';

-- Legion bar manager job, two News. Kept: 8cf58565 (links to the job itself).
update public.board_items set status = 'archived' where id = '8954ee53-4218-4398-a1f2-5250698e8b8a';

-- Darling Dog Care "closed through April 6" reads as closed now; its own site says nothing of it.
update public.board_items set status = 'archived' where id = '679840c4-269c-40ce-b381-02942269997a';
