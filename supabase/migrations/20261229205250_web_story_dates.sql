-- 26 website stories of the last 30 days get the date their own page gives (BP app area-news 12; Jesse, 2026-12-29:
-- "yes", to "Do you want me to put the true dates on those 26 live stories, so those four leave the Town feed now").
--
-- A story read from a website had no posted_at, so its age counted from the morning that found it: the tax levy story of
-- December 18 said "2d" on December 29. Each date is the page's article:published_time, else its JSON-LD datePublished,
-- read by morning.story_dates, which dates each new story from now on. With the feed's own rule, 7 days from the post
-- (private.news_cards), the levy, Perkins and St. Joseph Catholic School's two leave the Town feed. Data only.
--   2026-12-17  St. Joseph Catholic School: Cathedral college pathway
--   2026-12-17  St. Joseph Catholic School: Winter Gala raises $157,800
--   2026-12-18  Newsleaders of St. Joseph and Sartell-St. Stephen: City property-tax levy up 9.9%
--   2026-12-18  Newsleaders of St. Joseph and Sartell-St. Stephen: Perkins closes after 20 years
--   2026-12-24  St. Cloud LIVE: Drew Buslee fits in at CSB
--   2026-12-24  WJON: Winter storm crashes statewide
--   2026-12-24  St. Cloud LIVE: Sartell tops ROCORI 64-51
--   2026-12-22  SJU Athletic Activities: 5 Johnnies Named All-Americans
--   2026-12-21  Sisters of the Order of Saint Benedict: No Sunday 6 pm Mass for break
--   2026-12-18  Newsleaders of St. Joseph and Sartell-St. Stephen: Kids' swim academy coming
--   2026-12-18  Newsleaders of St. Joseph and Sartell-St. Stephen: Flags lowered for Chief Bell
--   2026-12-15  SJU Athletic Activities: SJU basketball climbs to No. 11
--   2026-12-15  SJU Athletic Activities: Feeney named All-America QB
--   2026-12-14  SJU Athletic Activities: Bailey Evans 4th in heptathlon
--   2026-12-13  SJU Athletic Activities: Two Johnnies win wrestling titles
--   2026-12-13  SJU Athletic Activities: SJU basketball tops Trine, 9-0
--   2026-12-12  SJU Athletic Activities: Johnnies football season ends
--   2026-12-11  Sisters of the Order of Saint Benedict: Art & Heritage Place closes Dec 22
--   2026-12-08  SJU Athletic Activities: SJU basketball ranked No. 20
--   2026-12-05  SJU Athletic Activities: SJU hockey ties, wins shootout
--   2026-12-04  Newsleaders of St. Joseph and Sartell-St. Stephen: Pie thanks from agency
--   2026-12-04  Newsleaders of St. Joseph and Sartell-St. Stephen: Putnam up for Leadership Award
--   2026-12-04  Newsleaders of St. Joseph and Sartell-St. Stephen: Bruno wins Heart of Community
--   2026-12-04  Newsleaders of St. Joseph and Sartell-St. Stephen: Recount confirms results
--   2026-12-03  SJU Athletic Activities: SJU soccer All-Region trio
--   2026-11-24  Sisters of the Order of Saint Benedict: Sisters end daily reflection blog
update public.board_items b set posted_at = v.posted_at
from (values
  ('586d5bf5-6432-43fb-89b6-7a18505cca1c'::uuid, '2026-12-17T18:30:03+00:00'::timestamptz),
  ('f1229291-575f-49b6-aea8-6a8ff5aa83b6'::uuid, '2026-12-17T18:00:54+00:00'::timestamptz),
  ('418b310a-fddf-4513-a7d8-7bffa06eb692'::uuid, '2026-12-18T18:40:49+00:00'::timestamptz),
  ('b8a6d1a8-736b-4734-8806-988d033be978'::uuid, '2026-12-18T18:45:59+00:00'::timestamptz),
  ('e2501585-e93b-43d3-affe-c1716e55c8b4'::uuid, '2026-12-24T18:00:00+00:00'::timestamptz),
  ('7a5cc751-f5e6-44c1-a38a-976ba829443d'::uuid, '2026-12-24T10:44:42+00:00'::timestamptz),
  ('4908c3e6-afac-4e74-88bf-e0d2fe0863f4'::uuid, '2026-12-24T00:34:39+00:00'::timestamptz),
  ('d1fcf7ec-d9e9-43c5-9803-ec086727c12f'::uuid, '2026-12-22T20:03:00+00:00'::timestamptz),
  ('e62da4fd-f35d-47c6-8eb5-bc92885d5a88'::uuid, '2026-12-21T14:41:46+00:00'::timestamptz),
  ('440604a0-42bf-477d-97d2-372f69619176'::uuid, '2026-12-18T22:50:05+00:00'::timestamptz),
  ('210f60df-171c-4de5-ab67-ac68e71feda9'::uuid, '2026-12-18T10:45:48+00:00'::timestamptz),
  ('e0325bf0-f0c3-4baa-a44c-74a0c45221a9'::uuid, '2026-12-15T22:51:00+00:00'::timestamptz),
  ('93b280b9-186f-4d1b-8162-ff6394d80877'::uuid, '2026-12-15T18:57:00+00:00'::timestamptz),
  ('a7436f7b-98f1-49cd-bda1-353dc5cc8c61'::uuid, '2026-12-14T23:47:00+00:00'::timestamptz),
  ('ddff42e2-fe0b-482c-aa0f-76fc36b93ba9'::uuid, '2026-12-13T06:12:00+00:00'::timestamptz),
  ('64bd1fd2-a562-4bb9-8b97-2fab41bebca2'::uuid, '2026-12-13T23:21:00+00:00'::timestamptz),
  ('366dd97e-eb7d-4e49-95b4-7f5160949032'::uuid, '2026-12-12T23:59:00+00:00'::timestamptz),
  ('0bcd84d7-51f1-4b15-a474-38a9ee1f5aa9'::uuid, '2026-12-11T18:45:36+00:00'::timestamptz),
  ('cb90acce-f572-431b-8e6c-02f574e876a5'::uuid, '2026-12-08T16:33:00+00:00'::timestamptz),
  ('5cd72e75-cb1e-4eb7-ad33-b4b16364c6c1'::uuid, '2026-12-05T05:20:00+00:00'::timestamptz),
  ('4efa635a-1844-4130-9708-42fb67c0fb7c'::uuid, '2026-12-04T19:00:24+00:00'::timestamptz),
  ('d582f176-6d9c-45fe-a0f5-6e3e6272cb6f'::uuid, '2026-12-04T17:40:30+00:00'::timestamptz),
  ('62d398e7-2e14-4412-91ef-1394cfe0b983'::uuid, '2026-12-04T17:50:19+00:00'::timestamptz),
  ('8f9485d3-4045-4081-83bb-ef7ebb96fb72'::uuid, '2026-12-04T10:40:04+00:00'::timestamptz),
  ('2ede5b23-62f0-48c3-84f4-9fdf5e8b196a'::uuid, '2026-12-03T00:04:00+00:00'::timestamptz),
  ('86f474bd-c99d-4e94-9554-494721587adb'::uuid, '2026-11-24T10:00:57+00:00'::timestamptz)
) as v(id, posted_at)
where b.id = v.id and b.posted_at is null;
