-- The Newsleaders' story on St. Joseph's 2027 tax levy, put in the Town feed by hand (Jesse's yes, 2026-12-26: BP app area-news 10).
-- The morning watch never read it: it came out Dec 18, before the paper's whole feed was watched.
-- Guards: only on the live database (the paper's own News of Dec 19 is there), and never twice.
insert into public.board_items (title, blurb, category, source_name, source_url, tier, status, starts_at, published_at, fetched_at,
  place_entry_id, newsroom)
select 'City property-tax levy up 9.9%',
  'Council voted 3-0 on Dec 7. The city''s total 2027 levy is $5.7 million.',
  'announcement', b.source_name, 'https://thenewsleaders.com/2027-st-joseph-tax-levy-to-increase-9-9-percent/', b.tier, 'published',
  null, now(), now(), b.place_entry_id, true
from public.board_items b
where b.id = '440604a0-42bf-477d-97d2-372f69619176'
  and not exists (select 1 from public.board_items x
    where x.source_url = 'https://thenewsleaders.com/2027-st-joseph-tax-levy-to-increase-9-9-percent/');
