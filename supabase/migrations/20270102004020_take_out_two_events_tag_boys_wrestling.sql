-- Two later Events two agents found wrong on their hosts' pages on 2027-01-01, and four photos of boys wrestling that
-- girls' Events could show (BP app watch-every-place 97).
-- Taken out (wrong_when): the shop's page offers this night on February 4 and April 8 only
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, wrong_when: the shop''s page offers this night on February 4 and April 8 only', jsonb_build_object('status', status)
from public.club_events where id = '453866bc-b2d1-47c4-982a-c188b75e5ef7';
update public.club_events set status = 'rejected', review_reason = 'wrong_when' where id = '453866bc-b2d1-47c4-982a-c188b75e5ef7';
-- Taken out (other): not a drumline show: the association lists no show on January 9, only its members' day of clinics
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, other: not a drumline show: the association lists no show on January 9, only its members'' day of clinics', jsonb_build_object('status', status)
from public.club_events where id = '9378f2f2-5729-4227-b045-7bbeb415972e';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '9378f2f2-5729-4227-b045-7bbeb415972e';
-- Each shows boys: a girls' Event falls back to its school's own picture (event_picture), as the other schools' do.
update public.place_photos set subjects = array['wrestling', 'boys'] where id in (347, 348, 414, 415) and subjects = array['wrestling'];
