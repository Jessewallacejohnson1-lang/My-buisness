-- Morning report 2026-12-22: the Royalton wrestling dual's title, two Community stories.
-- Fixed by hand (title): Title read 'Dual: Wrestling'; the MSHSL schedule lists a wrestling dual at Royalton on Jan 5.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Title read ''Dual: Wrestling''; the MSHSL schedule lists a wrestling dual at Royalton on Jan 5.', jsonb_build_object('title', title)
  from public.club_events where id = '063a474c-0b11-40cb-8eaa-56793624a680';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set title = 'Wrestling Dual' where id = '063a474c-0b11-40cb-8eaa-56793624a680';
  alter table public.club_events enable trigger club_events_moved;
end $$;
insert into public.board_items (id, title, blurb, category, source_name, source_url, status,
  published_at, fetched_at, place_entry_id, post_words, posted_at)
select 'c6bb7843-f1ee-58a6-be64-d55cdcc22df1'::uuid, 'Hailey wins Chamber Rising Star award', 'Golden Hour Tanning''s Hailey was honoured at the St. Joe Chamber Annual Celebration.', 'business', 'Golden Hour Tanning',
   'https://www.facebook.com/permalink.php?story_fbid=pfbid0uncaYnhm85Vm35fc6CEebNDKxHeGwRHBkk7QEZbeES4M2gtamQAdD6ss6HK9DWKel&id=61568532076427', 'published', now(), now(), 'golden-hour-tanning', 'Congratulations to Hailey on receiving the Rising Star award at the St. Joe Chamber Annual Celebration ⭐️. We are so proud of your work in the community and with your clients!', '2026-12-18T02:04:54.000Z'::timestamptz
where exists (select 1 from storage.objects where bucket_id = 'places' and name = 'st-joseph/news/news-90d320d74f.webp')
on conflict do nothing;
insert into public.place_photos (entry_id, news_id, town, url, source_url, kind, status, width, height)
select 'golden-hour-tanning', 'c6bb7843-f1ee-58a6-be64-d55cdcc22df1'::uuid, 'st-joseph', 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/st-joseph/news/news-90d320d74f.webp', 'https://www.facebook.com/permalink.php?story_fbid=pfbid0uncaYnhm85Vm35fc6CEebNDKxHeGwRHBkk7QEZbeES4M2gtamQAdD6ss6HK9DWKel&id=61568532076427', 'news', 'live', 526, 526
where exists (select 1 from public.board_items where id = 'c6bb7843-f1ee-58a6-be64-d55cdcc22df1'::uuid)
  and not exists (select 1 from public.place_photos where news_id = 'c6bb7843-f1ee-58a6-be64-d55cdcc22df1'::uuid);
insert into public.community_stories (news_id, why)
select 'c6bb7843-f1ee-58a6-be64-d55cdcc22df1'::uuid, 'popular on Facebook; two checks agreed'
where exists (select 1 from public.board_items where id = 'c6bb7843-f1ee-58a6-be64-d55cdcc22df1'::uuid)
on conflict (news_id) do nothing;
insert into public.board_items (id, title, blurb, category, source_name, source_url, status,
  published_at, fetched_at, place_entry_id, post_words, posted_at)
select '21319300-b35f-50fb-8a23-46e892a032d4'::uuid, 'Fiona Smith qualifies for Olympic Trials', 'The former CSB national champion made it in her first marathon, Dec. 6 in Sacramento.', 'campus', 'CSB Athletic Activities',
   'https://www.facebook.com/CSBAthletics/posts/pfbid02YhndpJ36jr2bNtDNR1CcnHSsSQ7vfLbHSCxxSXKjptZbcZJAndS6b4vNs4Hpjd6Xl', 'published', now(), now(), 'activities-athletic-csb', 'Former CSB multi-time national champion Fiona Smith qualified for the Olympic Trials in her first marathon on Dec. 6 in Sacramento! 

Read about the standout distance runner in today''s Magnifi Financial Bennie Feature! 

STORY: https://gobennies.com/news/2026/12/15/cross-country-former-csb-multi-time-national-champion-fiona-smith-qualifies-for-olympic-trials.aspx

#GoBennies', '2026-12-15T16:43:48.000Z'::timestamptz
where exists (select 1 from storage.objects where bucket_id = 'places' and name = 'st-joseph/news/news-d89e480cdd.webp')
on conflict do nothing;
insert into public.place_photos (entry_id, news_id, town, url, source_url, kind, status, width, height)
select 'activities-athletic-csb', '21319300-b35f-50fb-8a23-46e892a032d4'::uuid, 'st-joseph', 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/st-joseph/news/news-d89e480cdd.webp', 'https://www.facebook.com/CSBAthletics/posts/pfbid02YhndpJ36jr2bNtDNR1CcnHSsSQ7vfLbHSCxxSXKjptZbcZJAndS6b4vNs4Hpjd6Xl', 'news', 'live', 590, 332
where exists (select 1 from public.board_items where id = '21319300-b35f-50fb-8a23-46e892a032d4'::uuid)
  and not exists (select 1 from public.place_photos where news_id = '21319300-b35f-50fb-8a23-46e892a032d4'::uuid);
insert into public.community_stories (news_id, why)
select '21319300-b35f-50fb-8a23-46e892a032d4'::uuid, 'popular on Facebook; two checks agreed'
where exists (select 1 from public.board_items where id = '21319300-b35f-50fb-8a23-46e892a032d4'::uuid)
on conflict (news_id) do nothing;
insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split) values
  ('community-stories', '999c4efa-30e8-4302-91bc-955acee2f203', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '2f79385f-35f2-4306-9c28-762b268735bc', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '3556a4c0-dd73-41c0-b90c-96218058fbc1', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '9dbd711f-4a10-49fb-b608-48dd262c6f1e', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'c35afcfa-3e38-4e7b-920b-9f3297a894b6', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '3c1e4a86-bb3d-4f48-a5fe-d24388d2146e', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '9da0bacb-de44-403c-bf39-c77f8a792e81', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '792a245f-a24b-4dd4-864d-11e2d5c7138c', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '400309e3-cecf-4b91-b51a-149dd5f9111a', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'd17dd0c5-b645-45c5-b3cd-d67fcce1126e', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'fd36e1dc-bbd5-4a65-bd3b-61d70358da98', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '68f25e16-c335-4b25-8b53-a7ba2d72429e', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'ae23b158-d453-4d25-8701-6c1daa000f4e', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '0e137be4-dced-4bd8-adb4-45e985048c8e', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '5c0f627c-6d71-48e6-821a-717d71290933', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '0fab2483-c8bf-4242-8e4c-4105e8c14d9d', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1617297970433610', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1892497302885730', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1857687136363206', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-122200048772617735', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('community-stories', 'post-1789073646562567', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1196877266221026', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1675733931015262', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1671215358133786', 'both', '[true, true]'::jsonb, 0, 'true', false);
