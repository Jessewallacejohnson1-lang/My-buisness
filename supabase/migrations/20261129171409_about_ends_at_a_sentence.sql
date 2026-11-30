-- watch-every-place 61 (BP app docs/plans/watch-every-place/issues/61-abouts-cut-mid-sentence.md), Jesse's yes 2026-11-29.
-- Two Abouts the old clip cut mid-sentence with "…" end at their last whole sentence, as write_judged.clip now writes them.
-- The length guard leaves a row alone if its About changed since.
-- Roll back: none needed for the meaning; the cut words were a broken half sentence.
update public.club_events set description = left(description, 927)
 where id = '0ef98a72-19bd-49c8-a6e3-2c7953e7f7ca' and length(description) = 996;
update public.club_events set description = left(description, 883)
 where id = 'df3c21c3-d1df-4d8a-a137-d0861db49821' and length(description) = 987;
