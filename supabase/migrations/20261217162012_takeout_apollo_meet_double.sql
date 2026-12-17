-- Take-out (morning-report step 2; Town data loop, ledger row 220): Bound lists Apollo's Jan 23 Knowledge Bowl meet
-- under three ids, and two showed in the Town feed. Kept: "Knowledge Bowl Meet" (1153246f, 9 AM, its About). Out:
-- "Apollo Meet" (f0a97b99, 8:30 AM, no About, nobody going). write_judged.one_meet (b8437ea) stops a new copy.
-- A re-read keeps a row taken out. It holds only while the copy is still live.
update public.club_events set status = 'rejected', review_reason = 'other'
where id = 'f0a97b99-7332-4b8a-be25-b126b8570a8c' and status = 'approved';
