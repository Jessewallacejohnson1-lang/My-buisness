-- A website story's summary (BP app docs/plans/news, ticket 07). Jesse, 2026-12-31: "when you click on these news i want
-- them to grow into the news card so its a smooth transition not taking them to the link". The News page of a Newsroom's
-- story says what happened in a few sentences of Block Party's own, then a Read article button opens the outlet's site.
--
-- The morning job fills it (sources/scripts/story_summaries.py): one helper writes it from the story's page, a second
-- agrees to it. The phone reads it by id beside post_words, as it reads any published News (policy "read published
-- items"). Nothing else changes: get_town_feed, get_community_stories and apply_judged don't carry it.

alter table public.board_items add column summary text
  constraint board_items_summary_length check (char_length(summary) between 1 and 1000);

comment on column public.board_items.summary is
  'What a Newsroom''s website story says, in Block Party''s own words, 2 to 4 sentences (news 07); null for a post, and for a story no page could be read for.';
