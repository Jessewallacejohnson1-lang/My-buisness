-- A failing reader is named once, as a failing page is (BP app smooth-mornings 21). A reader's page is
-- often fetched as a page too, on the same sources row, and that fetch's good read clears the row's
-- failing_* fields the morning the reader fails, so the reader keeps its own memory: since when it has
-- been failing. morning.py prepare sets it the morning the reader starts failing (named in the report)
-- and clears it the morning it reads again (named "back"). The `watch` role's table grant covers it.

alter table public.sources add column if not exists reader_failing_since timestamptz;
