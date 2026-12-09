-- news-desk's first run (BP app news 01, Jesse's yes 2026-12-09): the day a News became Big News,
-- then the desk's calls on the News of Dec 6 to 9. A take-out archives; the feed judge's own calls are untouched.
alter table public.board_items add column if not exists big_news_on date;
comment on column public.board_items.big_news_on is
  'The day the news-desk agent picked this News as Big News (two checks agreed); null when it is not. BP app news 01.';

-- old
update public.board_items set status = 'archived' where id = '9d25bf91-cb12-42d2-a682-cdf2139eb8f6';
-- old
update public.board_items set status = 'archived' where id = '2fd8eee9-dec7-4501-b0de-bdee64c937d5';
-- double
update public.board_items set status = 'archived' where id = 'c230515b-4fad-4cf4-b27a-86a1d6757df3';
update public.board_items set blurb = 'Kids'' spring 2027 events; a gift idea for the holidays.' where id = '9fe65205-66d1-4903-ada3-11d7a0ef81c1';
update public.board_items set title = 'Stearns Electric returns capital credits', blurb = 'This year''s credits are back to members.' where id = '5fe0be24-7ec4-4c32-9890-7ee16acf5c02';
update public.board_items set title = 'Flowers for four occasions in 2027', blurb = '$150 prepaid, delivered; gift certificate for a card.' where id = '7c896dd5-2fbe-4924-914c-1dec1c1ac81d';
update public.board_items set title = 'Blunt magazine''s anniversary issue', blurb = '$35 at Krewe or online.' where id = 'c9c65b44-2219-4bd7-9276-fa536642bd42';
update public.board_items set title = 'Happy hour Wed to Fri at Krewe' where id = '98af3fa9-f183-4487-8608-baedd211dea7';
update public.board_items set title = 'CSB hockey falls late to St. Scholastica', blurb = 'No. 15 Bennies lose on a late goal.' where id = '3c4e5153-2878-41f2-a02f-fc4c4408e2aa';
update public.place_photos set status = 'retired' where news_id = '7594df62-14ad-4f0e-a641-fe20b79fb2e9' and id in (1934);
update public.board_items set big_news_on = current_date where id = '7594df62-14ad-4f0e-a641-fe20b79fb2e9';
