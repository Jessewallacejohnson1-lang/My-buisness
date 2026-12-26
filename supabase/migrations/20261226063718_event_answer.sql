-- Onboarding ticket 74 (BP app docs/plans/onboarding/issues/74-event-answer-picks-interests.md): what a new neighbour
-- typed for "What's an event you love going to?", kept on their own row so it can be read again when the lists change
-- (BP app feed-learns 26). Jesse's yes, 2026-12-24, by name: "the new column for the typed answer".
--
-- town_profiles.event_answer: the answer as the page keeps it, 60 letters at most; null is none. Only the
-- event-answer function writes it, once the app is past the birthday page and the neighbour is 13 or older, so
-- nothing an under-13 types leaves the phone. Private like the birthday, the gender and the color: town_profiles is
-- read only by its own account and the read-only ops role, and every function that reads someone else's row names its
-- columns, so none returns this one. It only adds: nothing that reads the table changes.
--
-- Apply this before the event-answer function is deployed: until then its save fails and it answers nothing.
-- Undo: `alter table public.town_profiles drop column event_answer`.

alter table public.town_profiles add column if not exists event_answer text
  constraint town_profiles_event_answer_check check (char_length(event_answer) between 1 and 60);
comment on column public.town_profiles.event_answer is
  'What was typed for "What''s an event you love going to?" in onboarding, 60 letters at most; null is none. Private to its own account (onboarding 74).';
