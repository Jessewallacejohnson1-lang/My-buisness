-- Two Minnesota Public Radio stories in by hand (BP app area-news 14; Jesse's yes, 2026-12-30): its page's Latest news
-- was empty, and a new outlet's first read takes nothing older. Published now, each with its own date (posted_at).
-- Guards: only on the live database (the station's own News of Dec 17 is there), and never twice.
insert into public.board_items (id, title, blurb, category, source_name, source_url, tier, status, published_at, fetched_at,
  posted_at, interests, place_entry_id, newsroom)
select 'c85f8bea-b75b-4288-b569-6f272d2609e4'::uuid, 'Monastery sisters talk prayer on MPR',
  'Hear Sister Katherine Kraft, 88, and Sister Laura Suhr, 38, at the monastery in St. Joseph.',
  'campus', 'Minnesota Public Radio', 'https://www.mprnews.org/episode/2026/12/24/rituals-for-a-lifetime-part-1-two-witches-and-two-nuns',
  1.5, 'published', now(), now(), '2026-12-24T12:00:00-06:00'::timestamptz, array['faith'], 'minnesota-public-radio', true
where exists (select 1 from public.board_items where source_name = 'Minnesota Public Radio' and title = 'MPR puzzle with $50 gift')
  and not exists (select 1 from public.board_items where source_url = 'https://www.mprnews.org/episode/2026/12/24/rituals-for-a-lifetime-part-1-two-witches-and-two-nuns');
insert into public.place_photos (entry_id, news_id, town, url, source_url, kind, status, width, height, credit, description, proposed_by)
select 'minnesota-public-radio', 'c85f8bea-b75b-4288-b569-6f272d2609e4'::uuid, 'st-joseph', 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/st-joseph/news/news-7f011ed16b.webp', 'https://www.mprnews.org/episode/2026/12/24/rituals-for-a-lifetime-part-1-two-witches-and-two-nuns', 'news', 'live', 2000, 1124, 'MPR News', 'Sister Laura Suhr, Cathy Wurzer and Sister Katherine Kraft at Saint Benedict''s Monastery', 'area-news 14'
where exists (select 1 from public.board_items where id = 'c85f8bea-b75b-4288-b569-6f272d2609e4'::uuid)
  and exists (select 1 from storage.objects where bucket_id = 'places' and name = 'st-joseph/news/news-7f011ed16b.webp');
insert into public.board_items (id, title, blurb, category, source_name, source_url, tier, status, published_at, fetched_at,
  posted_at, interests, place_entry_id, newsroom)
select '3bf66a79-8f57-445b-b823-e2d859173444'::uuid, 'CSB and SJU''s president on marriage',
  'Brian and Carol Bruess tell MPR what keeps a marriage happy. A repeat from April.',
  'campus', 'Minnesota Public Radio', 'https://www.mprnews.org/episode/2026/12/29/power-pairs-week-what-makes-a-happy-marriage',
  1.5, 'published', now(), now(), '2026-12-29T09:00:00-06:00'::timestamptz, array['campus'], 'minnesota-public-radio', true
where exists (select 1 from public.board_items where source_name = 'Minnesota Public Radio' and title = 'MPR puzzle with $50 gift')
  and not exists (select 1 from public.board_items where source_url = 'https://www.mprnews.org/episode/2026/12/29/power-pairs-week-what-makes-a-happy-marriage');
insert into public.place_photos (entry_id, news_id, town, url, source_url, kind, status, width, height, credit, description, proposed_by)
select 'minnesota-public-radio', '3bf66a79-8f57-445b-b823-e2d859173444'::uuid, 'st-joseph', 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/st-joseph/news/news-ab950b9ff1.webp', 'https://www.mprnews.org/episode/2026/12/29/power-pairs-week-what-makes-a-happy-marriage', 'news', 'live', 2000, 1123, 'MPR News', 'Brian Bruess, president of CSB and SJU, and Carol Bruess', 'area-news 14'
where exists (select 1 from public.board_items where id = '3bf66a79-8f57-445b-b823-e2d859173444'::uuid)
  and exists (select 1 from storage.objects where bucket_id = 'places' and name = 'st-joseph/news/news-ab950b9ff1.webp');
