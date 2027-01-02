-- Later Events two agents found wrong on their hosts' pages on 2027-01-01, two Knowledge Bowl days moved to the school that plays,
-- and four photos of boys wrestling that girls' Events could show (BP app watch-every-place 97 and 98; Jesse, 2027-01-01: "yes").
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
-- Taken out (other): the middle-size schools' day, on Cathedral's calendar for the venue alone: no school of ours is proved to play
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, other: the middle-size schools'' day, on Cathedral''s calendar for the venue alone: no school of ours is proved to play', jsonb_build_object('status', status)
from public.club_events where id = '1240af99-7459-4e96-befd-d3928a23e312';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '1240af99-7459-4e96-befd-d3928a23e312';
-- Fixed by hand (source_name, place_entry_id, activity_team): on Sartell's own calendar; Cathedral's lists all that is held at St. Cloud State
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: on Sartell''s own calendar; Cathedral''s lists all that is held at St. Cloud State', jsonb_build_object('source_name', source_name, 'place_entry_id', place_entry_id, 'activity_team', activity_team)
  from public.club_events where id = 'a616db03-fbc6-4371-9123-64c6250ef467';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_name = 'Sartell High School', place_entry_id = 'sartell-high-school', activity_team = 'sartell' where id = 'a616db03-fbc6-4371-9123-64c6250ef467';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (source_name, place_entry_id, activity_team): on Sartell's own calendar; Cathedral's lists all that is held at St. Cloud State
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: on Sartell''s own calendar; Cathedral''s lists all that is held at St. Cloud State', jsonb_build_object('source_name', source_name, 'place_entry_id', place_entry_id, 'activity_team', activity_team)
  from public.club_events where id = '831b9575-9b74-4192-826d-ef6c9032d4ad';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_name = 'Sartell High School', place_entry_id = 'sartell-high-school', activity_team = 'sartell' where id = '831b9575-9b74-4192-826d-ef6c9032d4ad';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Each shows boys: a girls' Event falls back to its school's own picture (event_picture), as the other schools' do.
update public.place_photos set subjects = array['wrestling', 'boys'] where id in (347, 348, 414, 415) and subjects = array['wrestling'];
