-- The word under the name in Search (places.category, BP app search-helpful 09) for two of the three Places Jesse asked
-- for on 2026-12-30: the primary category on each one's own Google Maps listing, as Google writes it. Two-checks (rule
-- `both`) agreed for each that the listing is this place (same name and street) and that the word says what it is.
-- Avon Hills Folk School gets none: its listing's category is "Non-profit organization", and both checks said that
-- names only its legal form, so the app keeps its type line. Data only; touches a row only while it has no word.
update public.places set category = 'Performing arts theater'
 where entry_id = 'paramount-center-for-the-arts' and category is null;
update public.places set category = 'Amphitheater'
 where entry_id = 'the-ledge-amphitheater' and category is null;
