-- Town data loop 487 (game|doubled|duluth-east): Duluth East vs Spring Lake Park, Tue Dec 29 1:30 PM at Sartell, came
-- in twice: MSHSL's copy (b51c227f, from Sartell's page) and Bound's (bea18213, from Apollo's page). Bound's comes out;
-- the row changes only while it is still approved.
update public.club_events set status = 'rejected', review_reason = 'other'
 where id = 'bea18213-259d-483c-b9c6-ff8b8eaa2728' and status = 'approved';
