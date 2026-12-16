-- Morning report 2026-12-16: take out a doubled Event.
-- 'TBD Knowledge Bowl vs North Branch' (Jan 23, Apollo, Bound comp h20261214…, no start time, a title naming no
-- opponent) is the same Knowledge Bowl meet at St. Cloud Apollo High School that day. Kept: 1153246f 'Knowledge Bowl
-- Meet' (9 AM, its About). Was status 'approved', review_reason null.
update public.club_events set status = 'rejected', review_reason = 'other'
where id = '2c90d1b5-4216-4cba-8581-86fc5059a245';
