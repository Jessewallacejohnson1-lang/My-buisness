-- Taken out (other), kept 7b57b2c3: The same game as Apollo Boys Basketball vs Champlin Park, read again from a post that names no sport
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 7b57b2c3. By hand, other: The same game as Apollo Boys Basketball vs Champlin Park, read again from a post that names no sport', jsonb_build_object('status', status)
from public.club_events where id = '20343917-35e0-4d6a-b96d-f2340c147de9';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '20343917-35e0-4d6a-b96d-f2340c147de9';
-- Taken out (other), kept 23caa455: The same workshop as Stationery Saturday, misspelled
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 23caa455. By hand, other: The same workshop as Stationery Saturday, misspelled', jsonb_build_object('status', status)
from public.club_events where id = '8bc0305f-c78d-4c2e-bb5a-0959a3112555';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '8bc0305f-c78d-4c2e-bb5a-0959a3112555';
-- Taken out (other), kept 25d5f60f: The same workshop as Stationery Saturday, misspelled
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 25d5f60f. By hand, other: The same workshop as Stationery Saturday, misspelled', jsonb_build_object('status', status)
from public.club_events where id = '178f54a5-c0a1-46b2-a758-b97bc498a203';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '178f54a5-c0a1-46b2-a758-b97bc498a203';
-- Taken out (other), kept 1579a1a5: The same game as Apollo Boys Basketball vs Spring Lake Park; a re-read put this rejected copy back to pending
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 1579a1a5. By hand, other: The same game as Apollo Boys Basketball vs Spring Lake Park; a re-read put this rejected copy back to pending', jsonb_build_object('status', status)
from public.club_events where id = 'b633feec-f616-4bfd-923b-3b2a692c6c0e';
update public.club_events set status = 'rejected', review_reason = 'other' where id = 'b633feec-f616-4bfd-923b-3b2a692c6c0e';
