-- Theology Day's talks name their own host, Saint John's School of Theology (Jesse's yes, 2026-12-30): three were listed first
-- from the diocese's paper, which has no page here, so Magnifica Humanitas showed no host. The School's own calendar
-- lists each at the same day, time and hall. From here on the morning job does this itself (write_judged.take_over).
-- Fixed by hand (source_name, source_uid, source_url, location, place_entry_id, lat, lng): The School of Theology's own calendar lists it; the diocese's paper only listed it first.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The School of Theology''s own calendar lists it; the diocese''s paper only listed it first.', jsonb_build_object('source_name', source_name, 'source_uid', source_uid, 'source_url', source_url, 'location', location, 'place_entry_id', place_entry_id, 'lat', lat, 'lng', lng)
  from public.club_events where id = 'a9212390-6083-4953-8b9d-5db110f7b769';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_name = 'Saint John''s School of Theology', source_uid = '5007485', source_url = 'https://my.csbsju.edu/public/events/5007485', location = 'Emmaus Hall, Collegeville', place_entry_id = 'sju', lat = '45.5786', lng = '-94.39502' where id = 'a9212390-6083-4953-8b9d-5db110f7b769';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (source_name, source_uid, source_url, location, place_entry_id, lat, lng): The School of Theology's own calendar lists it; the diocese's paper only listed it first.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The School of Theology''s own calendar lists it; the diocese''s paper only listed it first.', jsonb_build_object('source_name', source_name, 'source_uid', source_uid, 'source_url', source_url, 'location', location, 'place_entry_id', place_entry_id, 'lat', lat, 'lng', lng)
  from public.club_events where id = '9cb035eb-6aaa-443a-a4e1-68db77824c8c';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_name = 'Saint John''s School of Theology', source_uid = '5007514', source_url = 'https://my.csbsju.edu/public/events/5007514', location = 'Emmaus Hall, Collegeville', place_entry_id = 'sju', lat = '45.5786', lng = '-94.39502' where id = '9cb035eb-6aaa-443a-a4e1-68db77824c8c';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (source_name, source_uid, source_url, location, place_entry_id, lat, lng): The School of Theology's own calendar lists it; the diocese's paper only listed it first.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The School of Theology''s own calendar lists it; the diocese''s paper only listed it first.', jsonb_build_object('source_name', source_name, 'source_uid', source_uid, 'source_url', source_url, 'location', location, 'place_entry_id', place_entry_id, 'lat', lat, 'lng', lng)
  from public.club_events where id = '61148e6b-4c45-4e8c-91f0-f0984cd72e12';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_name = 'Saint John''s School of Theology', source_uid = '5007513', source_url = 'https://my.csbsju.edu/public/events/5007513', location = 'Emmaus Hall, Collegeville', place_entry_id = 'sju', lat = '45.5786', lng = '-94.39502' where id = '61148e6b-4c45-4e8c-91f0-f0984cd72e12';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Taken out (other), kept 35d10868, its About moved there: One talk listed twice: the same presenter, day, time and hall.
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 35d10868. By hand, other: One talk listed twice: the same presenter, day, time and hall.', jsonb_build_object('status', status)
from public.club_events where id = 'e43f7520-77fa-440b-8dbd-61169e0e0e12';
update public.club_events k set description = o.description from public.club_events o where k.id = '35d10868-a645-4b54-8c91-1fd0a87fd7e7' and o.id = 'e43f7520-77fa-440b-8dbd-61169e0e0e12';
update public.club_events set status = 'rejected', review_reason = 'other' where id = 'e43f7520-77fa-440b-8dbd-61169e0e0e12';
