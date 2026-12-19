-- An Event's link-preview picture (BP app framed-card 08; Jesse's yes by name, 2026-12-17: "yes" to "one new column
-- on Events for the card's address"). The morning's share_cards.py draws the app's Share card face for each Event with
-- no photo, saves it in Storage (places/event-cards/) and writes its address here; blockpartymn.com/e/<id> gives it
-- to Messages as og:image in place of the yellow og-card.png. Adds a column only: the watch role's table grant already
-- updates club_events, and every reader of the table reads it as it reads the rest.

alter table public.club_events add column share_card_url text;

comment on column public.club_events.share_card_url is
  'The Event''s link-preview card (Storage, places/event-cards/<id>-<hash>.jpg), drawn each morning by sources/scripts/share_cards.py for an Event with no photo. NULL: not drawn yet.';
