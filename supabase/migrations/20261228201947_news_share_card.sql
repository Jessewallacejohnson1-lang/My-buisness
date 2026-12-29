-- A News's link-preview picture (BP app share-sheet 04; Jesse's yes by name, 2026-12-28: "Yes to mock. I agree with all."
-- to "Add one column to News in the live database, for the address of the square picture"). share_cards.py news draws a
-- square for each published News whose photo isn't one (its whole flyer or photo, else its place's logo card), saves it in
-- Storage (places/news-cards/) and writes its address here; blockpartymn.com/news/<id> gives it to Messages as og:image.
-- Adds a column only.

alter table public.board_items add column share_card_url text;

comment on column public.board_items.share_card_url is
  'The News''s link-preview square (Storage, places/news-cards/<id>-<hash>.jpg), drawn by sources/scripts/share_cards.py news. NULL: its own photo is square, or not drawn yet.';
