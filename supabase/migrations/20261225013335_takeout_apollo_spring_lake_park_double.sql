-- Taken out (other), kept 1579a1a5, its About moved there: Apollo's Instagram post of the Dec 29 8:30 PM boys basketball game the league's schedule already lists
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 1579a1a5. By hand, other: Apollo''s Instagram post of the Dec 29 8:30 PM boys basketball game the league''s schedule already lists', jsonb_build_object('status', status)
from public.club_events where id = 'b633feec-f616-4bfd-923b-3b2a692c6c0e';
update public.club_events k set description = o.description from public.club_events o where k.id = '1579a1a5-83b0-4181-ad98-1f2872f0f9e2' and o.id = 'b633feec-f616-4bfd-923b-3b2a692c6c0e';
update public.club_events set status = 'rejected', review_reason = 'other' where id = 'b633feec-f616-4bfd-923b-3b2a692c6c0e';
