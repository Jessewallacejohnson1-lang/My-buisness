-- Morning report 2026-12-20. One Event taken out, no News.
-- 8a7beca5 "CSB Basketball: D-III Championship" (Mar 20, Cedar Rapids): a postseason placeholder on CSB's schedule.
-- CSB has not qualified; its About says the team plays in it. If CSB gets there, the real game comes with its opponent.
-- Nothing doubled kept: no other copy.
update public.club_events
   set status = 'rejected', review_reason = 'other'
 where id = '8a7beca5-6279-4b97-b453-ce5159c7b3c8';
