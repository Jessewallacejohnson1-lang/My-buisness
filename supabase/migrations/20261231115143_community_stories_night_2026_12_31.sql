insert into public.board_items (id, title, blurb, category, source_name, source_url, status,
  published_at, fetched_at, place_entry_id, post_words, posted_at)
select 'd520ae2f-27c4-5af4-9d2e-6a6dcf4c6bc6'::uuid, 'Trey Feeney wins the Gagliardi Trophy', 'Named the most outstanding Division III football player in the nation', 'campus', 'SJU Athletic Activities',
   'https://www.facebook.com/SJUJohnnies/posts/pfbid0h6m9sGcdgehPmqeZz3LF4VioR3EeWx1GbR9Xc76YHr3tSJV5MahFJ3PeFJAE2bzwl', 'published', now(), now(), 'activities-athletic-sju', '𝐀 𝐥𝐞𝐠𝐚𝐜𝐲 𝐟𝐮𝐥𝐟𝐢𝐥𝐥𝐞𝐝. 𝐀 𝐭𝐫𝐚𝐝𝐢𝐭𝐢𝐨𝐧 𝐮𝐧𝐫𝐢𝐯𝐚𝐥𝐞𝐝. Trey Feeney is the most outstanding Division III football player in the nation and the recipient of the 2026 Gagliardi Trophy presented by Stearns Bank.

RELEASE: https://gojohnnies.com/news/2026/12/30/football-feeney-wins-2026-gagliardi-trophy-as-division-iiis-most-outstanding-player.aspx

#GoJohnnies', '2026-12-31T00:31:57.000Z'::timestamptz
where exists (select 1 from storage.objects where bucket_id = 'places' and name = 'st-joseph/news/news-ffd101d10c.webp')
on conflict do nothing;
insert into public.place_photos (entry_id, news_id, town, url, source_url, kind, status, width, height)
select 'activities-athletic-sju', 'd520ae2f-27c4-5af4-9d2e-6a6dcf4c6bc6'::uuid, 'st-joseph', 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/st-joseph/news/news-ffd101d10c.webp', 'https://www.facebook.com/SJUJohnnies/posts/pfbid0h6m9sGcdgehPmqeZz3LF4VioR3EeWx1GbR9Xc76YHr3tSJV5MahFJ3PeFJAE2bzwl', 'news', 'live', 517, 640
where exists (select 1 from public.board_items where id = 'd520ae2f-27c4-5af4-9d2e-6a6dcf4c6bc6'::uuid)
  and not exists (select 1 from public.place_photos where news_id = 'd520ae2f-27c4-5af4-9d2e-6a6dcf4c6bc6'::uuid);
insert into public.community_stories (news_id, why)
select 'd520ae2f-27c4-5af4-9d2e-6a6dcf4c6bc6'::uuid, 'popular on Facebook; two checks agreed'
where exists (select 1 from public.board_items where id = 'd520ae2f-27c4-5af4-9d2e-6a6dcf4c6bc6'::uuid)
on conflict (news_id) do nothing;
insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split) values
  ('community-stories', '5e227bca-9bd2-4529-90ee-6bc7458eb69f', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '4d94c72d-66e8-46aa-99e9-942bebff1f88', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '6cf52dfa-7060-4671-9bbd-6cc6386edceb', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '8a1801a4-2a76-4cbb-82af-b05f0b363f2e', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '1d5d5d81-48c7-46e2-8b93-0b0a76ba9709', 'both', '[false, true]'::jsonb, 0, 'false', true),
  ('community-stories', 'a58fec93-0307-4c63-b98a-13bce943cf5b', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '161c6d50-29a0-4db7-b4ca-1f92e2c49241', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'e41d4b07-4d06-47a4-a275-d09b8230571e', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '3bf66a79-8f57-445b-b823-e2d859173444', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'c85f8bea-b75b-4288-b569-6f272d2609e4', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '59b29be0-0e80-4478-a025-6c0db543c2bf', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'af4ddebe-4b9b-4218-9ab9-50ea6d733280', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '9c670222-9880-4fbb-8435-d75e8d0655a3', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '13de5395-c3d2-4dd9-b575-6f721b505cad', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'b0dc0cc4-2f22-4ab1-9ff2-65b90b7d9ea1', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', '11046533-edd7-4b10-b402-2ab89a1fbcab', 'both', '[false, false]'::jsonb, 0, 'false', false),
  ('community-stories', 'post-1823568046437775', 'both', '[true, true]'::jsonb, 0, 'true', false);
