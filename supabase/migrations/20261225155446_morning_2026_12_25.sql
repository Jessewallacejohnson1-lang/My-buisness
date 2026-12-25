-- Morning report 2026-12-25: take-outs, hand fixes and Community stories (Jesse's standing yes, 2026-10-29 and 2026-11-03).

-- Taken out (other), kept e530391f: The parish's page for the lock-in is gone (404); the Diocese's Jan 23 evening for grades 6 to 8 is now listed as Winter Spectacular, 3 to 11 PM.
insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as e530391f. By hand, other: The parish''s page for the lock-in is gone (404); the Diocese''s Jan 23 evening for grades 6 to 8 is now listed as Winter Spectacular, 3 to 11 PM.', jsonb_build_object('status', status)
from public.club_events where id = '2825466b-5322-4148-82b3-d1239edc7b39';
update public.club_events set status = 'rejected', review_reason = 'other' where id = '2825466b-5322-4148-82b3-d1239edc7b39';

-- Fixed by hand (title): The school is Lakeville South; Bound's page misspells it.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The school is Lakeville South; Bound''s page misspells it.', jsonb_build_object('title', title)
  from public.club_events where id = '9378f2f2-5729-4227-b045-7bbeb415972e';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set title = 'Drumline at Lakeville South High School' where id = '9378f2f2-5729-4227-b045-7bbeb415972e';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (source_url): badhabitbrewing.com does not exist; the brewery's own calendar page is badhabitbeer.com/events, and it lists this.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: badhabitbrewing.com does not exist; the brewery''s own calendar page is badhabitbeer.com/events, and it lists this.', jsonb_build_object('source_url', source_url)
  from public.club_events where id = '4f138db2-1c7e-4c2a-a970-4afc46f62c3c';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_url = 'https://www.badhabitbeer.com/events' where id = '4f138db2-1c7e-4c2a-a970-4afc46f62c3c';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (source_url): badhabitbrewing.com does not exist; the brewery's own calendar page is badhabitbeer.com/events, and it lists this.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: badhabitbrewing.com does not exist; the brewery''s own calendar page is badhabitbeer.com/events, and it lists this.', jsonb_build_object('source_url', source_url)
  from public.club_events where id = 'a3831a11-62d7-4c99-b3c0-424bdbf0f1ea';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_url = 'https://www.badhabitbeer.com/events' where id = 'a3831a11-62d7-4c99-b3c0-424bdbf0f1ea';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Fixed by hand (source_url): badhabitbrewing.com does not exist; the brewery's own calendar page is badhabitbeer.com/events, and it lists this.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: badhabitbrewing.com does not exist; the brewery''s own calendar page is badhabitbeer.com/events, and it lists this.', jsonb_build_object('source_url', source_url)
  from public.club_events where id = '386dd848-9d3b-4b34-9243-5c1e2acd04e8';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_url = 'https://www.badhabitbeer.com/events' where id = '386dd848-9d3b-4b34-9243-5c1e2acd04e8';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Taken out (old): Dec 23's snow day, still saying closed 'today'.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, old: Dec 23''s snow day, still saying closed ''today''.', jsonb_build_object('status', status)
from public.board_items where id = '8cd1373f-1bc1-41e9-af82-d1a695a673cf';
update public.board_items set status = 'archived' where id = '8cd1373f-1bc1-41e9-af82-d1a695a673cf';

-- Taken out (old): Dec 24's early closing, still saying 'today' on Christmas Day.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, old: Dec 24''s early closing, still saying ''today'' on Christmas Day.', jsonb_build_object('status', status)
from public.board_items where id = '00b93fa8-1e3e-4f90-80f7-e07df48b9f4f';
update public.board_items set status = 'archived' where id = '00b93fa8-1e3e-4f90-80f7-e07df48b9f4f';

-- Taken out (junk): A legal notice that commissioners may attend a meeting; nothing for a neighbour, as the two before it.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, junk: A legal notice that commissioners may attend a meeting; nothing for a neighbour, as the two before it.', jsonb_build_object('status', status)
from public.board_items where id = 'f5eaab06-fcdf-46b3-8c4d-421d71999666';
update public.board_items set status = 'archived' where id = 'f5eaab06-fcdf-46b3-8c4d-421d71999666';

-- Taken out (junk): A national like-and-comment post from USPS, not town news.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, junk: A national like-and-comment post from USPS, not town news.', jsonb_build_object('status', status)
from public.board_items where id = '6e2997be-77b6-4ff4-8cc7-9f0be1f32190';
update public.board_items set status = 'archived' where id = '6e2997be-77b6-4ff4-8cc7-9f0be1f32190';

-- Taken out (old): Both judges: the flyer's sale ended Sunday, Dec 20.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, old: Both judges: the flyer''s sale ended Sunday, Dec 20.', jsonb_build_object('status', status)
from public.board_items where id = 'a4e04190-ea45-4374-89d1-9125d6038773';
update public.board_items set status = 'archived' where id = 'a4e04190-ea45-4374-89d1-9125d6038773';

-- Taken out (old): The donuts were for Sunday, Dec 20.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, old: The donuts were for Sunday, Dec 20.', jsonb_build_object('status', status)
from public.board_items where id = '5c0f627c-6d71-48e6-821a-717d71290933';
update public.board_items set status = 'archived' where id = '5c0f627c-6d71-48e6-821a-717d71290933';

-- Taken out (old): Gifts to buy before Christmas; it is Christmas Day.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, old: Gifts to buy before Christmas; it is Christmas Day.', jsonb_build_object('status', status)
from public.board_items where id = '70db39e0-ecf8-4266-a2e9-54431c51bf90';
update public.board_items set status = 'archived' where id = '70db39e0-ecf8-4266-a2e9-54431c51bf90';

-- Taken out (old): The shop closed for the winter on Dec 24, so there is no flavor to get.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'By hand, old: The shop closed for the winter on Dec 24, so there is no flavor to get.', jsonb_build_object('status', status)
from public.board_items where id = '428d4e81-8e54-4a19-8b0a-12c7e91f6cfb';
update public.board_items set status = 'archived' where id = '428d4e81-8e54-4a19-8b0a-12c7e91f6cfb';

-- Taken out (double), kept fe5882f0: The same winter break; the copy kept has its dates.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as fe5882f0. By hand, double: The same winter break; the copy kept has its dates.', jsonb_build_object('status', status)
from public.board_items where id = 'bd83498b-8cc7-4e49-aac4-c7023ce5980f';
update public.board_items set status = 'archived' where id = 'bd83498b-8cc7-4e49-aac4-c7023ce5980f';

-- Taken out (double), kept d1fcf7ec: The same five on D3football.com's team; SJU's own copy names them.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as d1fcf7ec. By hand, double: The same five on D3football.com''s team; SJU''s own copy names them.', jsonb_build_object('status', status)
from public.board_items where id = 'd9c9315a-03d2-4016-a954-fe0398389f66';
update public.board_items set status = 'archived' where id = 'd9c9315a-03d2-4016-a954-fe0398389f66';

-- Taken out (double), kept b5d123e4: The same shop's closings; the copy kept adds Jan 1 and 2.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as b5d123e4. By hand, double: The same shop''s closings; the copy kept adds Jan 1 and 2.', jsonb_build_object('status', status)
from public.board_items where id = '45582817-03d8-4d78-832f-115828bac087';
update public.board_items set status = 'archived' where id = '45582817-03d8-4d78-832f-115828bac087';

-- Taken out (double), kept 50a24db5: The same libraries' break; its open hours were for Dec 22 and 23.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'taken out', 'Same as 50a24db5. By hand, double: The same libraries'' break; its open hours were for Dec 22 and 23.', jsonb_build_object('status', status)
from public.board_items where id = '3556a4c0-dd73-41c0-b90c-96218058fbc1';
update public.board_items set status = 'archived' where id = '3556a4c0-dd73-41c0-b90c-96218058fbc1';

-- Fixed by hand (blurb): It said stock up before they close; they closed Dec 24.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: It said stock up before they close; they closed Dec 24.', jsonb_build_object('blurb', blurb)
from public.board_items where id = 'fe5882f0-a137-4cd4-a5e7-08c2ef850e9e';
update public.board_items set blurb = 'On winter break; back in the new year.' where id = 'fe5882f0-a137-4cd4-a5e7-08c2ef850e9e';

-- Fixed by hand (ends_on): The shop's page also lists Jan 1 and 2 closed.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: The shop''s page also lists Jan 1 and 2 closed.', jsonb_build_object('ends_on', ends_on)
from public.board_items where id = 'b5d123e4-5533-4a06-aa66-eb056367f4da';
update public.board_items set ends_on = '2027-01-02' where id = 'b5d123e4-5533-4a06-aa66-eb056367f4da';

-- Fixed by hand (ends_on): Christmas hours end with Dec 25.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: Christmas hours end with Dec 25.', jsonb_build_object('ends_on', ends_on)
from public.board_items where id = '4419ad40-ddc7-4a5b-89a7-bd157471142e';
update public.board_items set ends_on = '2026-12-25' where id = '4419ad40-ddc7-4a5b-89a7-bd157471142e';

-- Fixed by hand (ends_on): Christmas hours end with Dec 25.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: Christmas hours end with Dec 25.', jsonb_build_object('ends_on', ends_on)
from public.board_items where id = '49bebf9e-1e15-4416-af13-d07d4a4b94b5';
update public.board_items set ends_on = '2026-12-25' where id = '49bebf9e-1e15-4416-af13-d07d4a4b94b5';

-- Fixed by hand (ends_on): It gives New Year's Day hours too.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: It gives New Year''s Day hours too.', jsonb_build_object('ends_on', ends_on)
from public.board_items where id = '701e1825-e425-44bc-9004-6ebf9b2239b0';
update public.board_items set ends_on = '2027-01-01' where id = '701e1825-e425-44bc-9004-6ebf9b2239b0';

-- Fixed by hand (source_url): badhabitbrewing.com does not exist; the brewery's own calendar lists these hours.
insert into public.feed_judgments (news_id, title, read_as, outcome, why, was)
select id, title, 'by hand', 'fixed', 'By hand: badhabitbrewing.com does not exist; the brewery''s own calendar lists these hours.', jsonb_build_object('source_url', source_url)
from public.board_items where id = '84e4415e-e0ff-42ca-a7a3-27e802764cd5';
update public.board_items set source_url = 'https://www.badhabitbeer.com/events' where id = '84e4415e-e0ff-42ca-a7a3-27e802764cd5';

-- Community stories (friends 25)
insert into public.community_stories (news_id, why) values
  ('672be9a8-3c5a-4675-baab-d70048c6e207'::uuid, 'two checks agreed'),
  ('3610e790-9b89-471b-a766-02f0cacb9fce'::uuid, 'two checks agreed'),
  ('540daa0e-f0c5-4893-8098-20ca041779b2'::uuid, 'two checks agreed')
on conflict (news_id) do nothing;
insert into public.board_items (id, title, blurb, category, source_name, source_url, status,
  published_at, fetched_at, place_entry_id, post_words, posted_at)
select 'e9e98326-a6d4-5ec0-9269-013ffd9020e0'::uuid, 'Bennie alum joins U.S. Olympic board', 'Corie Barry ''97 is a CSB+SJU trustee and the former CEO of Best Buy.', 'campus', 'College of Saint Benedict',
   'https://www.facebook.com/csbsju/posts/pfbid031SgTtrJnCCVzNnymJyhTPqU5xLZ6AUdCHua1BNPKfR1ip6Kqkhpihei8DEE4Pf36l', 'published', now(), now(), 'csb', 'Congratulations to Corie Barry ’97, Saint Ben’s alumna, CSB+SJU trustee and former Best Buy CEO, on her appointment to the U.S. Olympic & Paralympic Committee Board of Directors!

We’re proud to celebrate this latest milestone in her career. Read more here: https://www.csbsju.edu/news/corie-barry-97-appointed-to-united-states-olympic-and-paralympic-committee-board-of-directors/', '2026-12-22T17:22:03.000Z'::timestamptz
where exists (select 1 from storage.objects where bucket_id = 'places' and name = 'st-joseph/news/news-4783e7cd2c.webp')
on conflict do nothing;
insert into public.place_photos (entry_id, news_id, town, url, source_url, kind, status, width, height)
select 'csb', 'e9e98326-a6d4-5ec0-9269-013ffd9020e0'::uuid, 'st-joseph', 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/st-joseph/news/news-4783e7cd2c.webp', 'https://www.facebook.com/csbsju/posts/pfbid031SgTtrJnCCVzNnymJyhTPqU5xLZ6AUdCHua1BNPKfR1ip6Kqkhpihei8DEE4Pf36l', 'news', 'live', 514, 720
where exists (select 1 from public.board_items where id = 'e9e98326-a6d4-5ec0-9269-013ffd9020e0'::uuid)
  and not exists (select 1 from public.place_photos where news_id = 'e9e98326-a6d4-5ec0-9269-013ffd9020e0'::uuid);
insert into public.community_stories (news_id, why)
select 'e9e98326-a6d4-5ec0-9269-013ffd9020e0'::uuid, 'popular on Facebook; two checks agreed'
where exists (select 1 from public.board_items where id = 'e9e98326-a6d4-5ec0-9269-013ffd9020e0'::uuid)
on conflict (news_id) do nothing;
insert into public.board_items (id, title, blurb, category, source_name, source_url, status,
  published_at, fetched_at, place_entry_id, post_words, posted_at)
select '256874b6-accb-5f00-bd9b-8876c52d2921'::uuid, 'United Way donates socks to Kennedy', 'They came from United Way of Central Minnesota''s Socktober drive.', 'school', 'District 742',
   'https://www.facebook.com/isd742.org/posts/pfbid0NYP9ABuoSSdemxtxu6qPCeUxjq7u3UMiFhBgaebc6CuzJm5Pt4vLqCaVGCo8r6Pel', 'published', now(), now(), 'st-cloud-area-school-district-742', 'Thank you, United Way of Central Minnesota, for donating socks to Kennedy Community School! Your Socktober drive makes a big difference to our students.', '2026-12-22T14:00:02.000Z'::timestamptz
where exists (select 1 from storage.objects where bucket_id = 'places' and name = 'st-joseph/news/news-095b625333.webp')
on conflict do nothing;
insert into public.place_photos (entry_id, news_id, town, url, source_url, kind, status, width, height)
select 'st-cloud-area-school-district-742', '256874b6-accb-5f00-bd9b-8876c52d2921'::uuid, 'st-joseph', 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/st-joseph/news/news-095b625333.webp', 'https://www.facebook.com/isd742.org/posts/pfbid0NYP9ABuoSSdemxtxu6qPCeUxjq7u3UMiFhBgaebc6CuzJm5Pt4vLqCaVGCo8r6Pel', 'news', 'live', 810, 540
where exists (select 1 from public.board_items where id = '256874b6-accb-5f00-bd9b-8876c52d2921'::uuid)
  and not exists (select 1 from public.place_photos where news_id = '256874b6-accb-5f00-bd9b-8876c52d2921'::uuid);
insert into public.community_stories (news_id, why)
select '256874b6-accb-5f00-bd9b-8876c52d2921'::uuid, 'popular on Facebook; two checks agreed'
where exists (select 1 from public.board_items where id = '256874b6-accb-5f00-bd9b-8876c52d2921'::uuid)
on conflict (news_id) do nothing;
insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split) values
  ('community-stories', 'e2501585-e93b-43d3-affe-c1716e55c8b4', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '59e7b2d0-4f83-47eb-bf5b-6309610905b5', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '9a48d1ca-49d5-4713-af85-31c064fbb09e', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '5e7b347e-2941-40a1-bbd7-879146c98e31', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '701e1825-e425-44bc-9004-6ebf9b2239b0', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '672be9a8-3c5a-4675-baab-d70048c6e207', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('community-stories', '3610e790-9b89-471b-a766-02f0cacb9fce', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('community-stories', 'bd83498b-8cc7-4e49-aac4-c7023ce5980f', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '61f989b9-e803-45ca-a0e1-5bc6939bb656', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '540daa0e-f0c5-4893-8098-20ca041779b2', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('community-stories', 'c4b52c7a-7232-4e36-aca0-958232b65a4b', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '49bebf9e-1e15-4416-af13-d07d4a4b94b5', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'c3d10db1-4440-47f7-9ab3-b6dc14986f30', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '6e2997be-77b6-4ff4-8cc7-9f0be1f32190', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'a4e04190-ea45-4374-89d1-9125d6038773', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'a606882e-5298-40e1-8383-b6e73ad6bdd2', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'c9bd741f-f4e2-4ac5-b4ac-a3b150564fb6', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '175b0331-3303-4e88-b042-e6c6be6109a2', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '70db39e0-ecf8-4266-a2e9-54431c51bf90', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '394a8558-979e-431a-afe9-181a6a5716f8', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '769f0549-b19d-491b-89fe-6c1ceeb547c5', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1610754571080081', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('community-stories', 'post-1897522169049910', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1791744636291712', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1792523722880470', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('community-stories', 'post-1793972869402222', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1818040883661884', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1813008820827031', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1815416280586285', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1206022781814775', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-122210444816472190', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1483406423770813', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1685441073593178', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1646839467486615', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1927405465630848', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1735613524799959', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1610600391093958', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1824240302830061', 'both', '[false, false]'::jsonb, 0, 'false', false);
