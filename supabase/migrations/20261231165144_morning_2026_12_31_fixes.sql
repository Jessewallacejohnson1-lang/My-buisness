-- Morning report 2026-12-31, Jesse's yes to all: two Events fixed from their host's own page, one campus Mass in winter break taken out.
-- Fixed by hand (start_time, all_day): The Paramount's page: Fri, Jan 15, 2027, 1:30 pm and 7:30 pm
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The Paramount''s page: Fri, Jan 15, 2027, 1:30 pm and 7:30 pm', jsonb_build_object('start_time', start_time, 'all_day', all_day)
  from public.club_events where id = '00e3cc59-566a-471a-b8fe-d306939aaccf';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set start_time = '1:30 PM', all_day = 'false' where id = '00e3cc59-566a-471a-b8fe-d306939aaccf';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (start_time, all_day, price, description): The Paramount's page: Thu, Jan 21, 2027, 1:30 pm and 7:30 pm; the price was cut off
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The Paramount''s page: Thu, Jan 21, 2027, 1:30 pm and 7:30 pm; the price was cut off', jsonb_build_object('start_time', start_time, 'all_day', all_day, 'price', price, 'description', description)
  from public.club_events where id = 'cc62bb55-8d7d-443e-a818-fcf07553b8b0';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set start_time = '1:30 PM', all_day = 'false', price = 'Zone 1 $35, Zone 2 $33; groups of 20+ $3 off; plus $3.50 and $.50 fees', description = 'The Texas Tenors are a trio of classically trained tenors, Marcus Collins, JC Fisher and John Hagen, who became the third highest selling act in the history of America''s Got Talent after appearing in 2009. They have 5 studio albums, 3 PBS specials and 3 Emmy Awards, and the show mixes music from their new #1 album with patriotic favorites, country and classical. There are two shows, 1:30 PM and 7:30 PM.' where id = 'cc62bb55-8d7d-443e-a818-fcf07553b8b0';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Taken out (other): Jesse's yes: Jan 3 is in winter break, the Mass is held each week of the academic year, and the Abbey's own Sunday schedule has none at 9 PM
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, other: Jesse''s yes: Jan 3 is in winter break, the Mass is held each week of the academic year, and the Abbey''s own Sunday schedule has none at 9 PM', jsonb_build_object('status', status)
from public.club_events where id = 'fdba7266-785a-4662-b3ed-099c1780f5e1';
update public.club_events set status = 'rejected', review_reason = 'other' where id = 'fdba7266-785a-4662-b3ed-099c1780f5e1';
