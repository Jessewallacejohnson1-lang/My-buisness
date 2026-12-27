-- The Newsleaders' story on the Sartell Perkins closing for good, put in the Town feed by hand (Jesse's yes, 2026-12-26).
-- The morning watch never read it: it came out Dec 18, before the paper's whole feed was watched.
-- Area news (its town is Sartell), published now: a place the whole area knows closing for good (news-importance.md).
-- Guards: only on the live database (the paper's own News of Dec 19 is there), and never twice.
insert into public.board_items (title, blurb, category, source_name, source_url, tier, status, starts_at, published_at, fetched_at,
  place_entry_id, newsroom, town)
select 'Perkins closes after 20 years',
  'Closed for good Dec 7. The St. Cloud Perkins is still open.',
  'business', b.source_name, 'https://thenewsleaders.com/many-stunned-saddened-by-perkins-closure/', b.tier, 'published',
  null, now(), now(), b.place_entry_id, true, 'Sartell'
from public.board_items b
where b.id = '440604a0-42bf-477d-97d2-372f69619176'
  and not exists (select 1 from public.board_items x
    where x.source_url = 'https://thenewsleaders.com/many-stunned-saddened-by-perkins-closure/');
