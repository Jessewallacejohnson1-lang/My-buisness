-- Two games between two teams from away, still up when the rule that stops new ones landed (Jesse's yes, 2026-12-29; BP app
-- watch-every-place 77).
-- Taken out (other): No team from around St. Joseph plays in it; Jesse's yes, 2026-12-29
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, other: No team from around St. Joseph plays in it; Jesse''s yes, 2026-12-29', jsonb_build_object('status', status)
from public.club_events where id = '5e11f929-9b43-48d4-b3a5-88d6c191941b';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '5e11f929-9b43-48d4-b3a5-88d6c191941b';
-- Taken out (other): No team from around St. Joseph plays in it; Jesse's yes, 2026-12-29
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, other: No team from around St. Joseph plays in it; Jesse''s yes, 2026-12-29', jsonb_build_object('status', status)
from public.club_events where id = '057e4d73-fc00-4355-b7de-0082f51540c7';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '057e4d73-fc00-4355-b7de-0082f51540c7';
