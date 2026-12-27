-- The St. Cloud Times' story on St. Joseph's street plan, put in the Town feed by hand before the Jan 4 vote (Jesse's yes,
-- 2026-12-26: BP app area-news 10). A plan, not a decision: the City's letter to residents says the soonest vote is Jan 4.
-- The outlet has no page in the app, so its card shows its first letter.
-- Guards: only on the live database (the tax levy News of the same day is there), and never twice.
insert into public.board_items (title, blurb, category, source_name, source_url, tier, status, starts_at, published_at, fetched_at,
  place_entry_id, newsroom)
select 'City plans to leave the alleys gravel',
  'Homes would pay for street work, not new sewer lines. The council could vote Jan 4.',
  'announcement', 'St. Cloud Times', 'https://www.sctimes.com/story/news/local/2026/12/22/st-joseph-changes-road-plan-to-save-residents-money-after-outcry/93346701007/', '1.5', 'published',
  null, now(), now(), null, true
from public.board_items b
where b.id = '418b310a-fddf-4513-a7d8-7bffa06eb692'
  and not exists (select 1 from public.board_items x
    where x.source_url = 'https://www.sctimes.com/story/news/local/2026/12/22/st-joseph-changes-road-plan-to-save-residents-money-after-outcry/93346701007/');

-- Two-checks: the first short line was refused by both, the corrected one agreed by both.
insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split) values
  ('council-news', 'st-cloud-times-2026-12-22-alleys', 'both', '[false, false]'::jsonb, 0, 'false', false);
insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split) values
  ('council-news', 'st-cloud-times-2026-12-22-alleys-v2', 'both', '[true, true]'::jsonb, 0, 'true', false);
