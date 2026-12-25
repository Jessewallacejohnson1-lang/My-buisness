-- BP app codebase-health-5 07: which Places are for adults, one answer on the Place's row.
--
-- places.for_adults is true when the place keeps itself to 18+ or 21+ (adults_only, set by hand) or its kind
-- (primary_type) is an adults' kind: somewhere to drink, or a shop that sells only to adults. Postgres fills it on
-- every insert and update, so a new town's liquor store needs no hand step. Onboarding's Follow 3 reads only this:
-- nobody under 18 is offered such a Place to follow.
--
-- The kinds are Google's and Overture's words and OpenStreetMap's, which a registry category keeps
-- (`shop=alcohol` arrives as `alcohol`, sources/scripts/place_rows.py). A bar and grill is a restaurant: not here.
--
-- adults_only is not filled from the kind (Jesse, 2026-12-23: "keep for teens on if excplicitly said 21 plus").
-- private.adults_only keeps a flagged Place's Events and News from somebody under 18 across the Town feed, and his
-- rule of 2026-10-25 holds that to a place whose own pages say 18+ or 21+ (Milk & Honey Ciders welcomes kids).
alter table public.places add column for_adults boolean generated always as (
  adults_only or coalesce(primary_type in (
    'bar', 'pub', 'wine_bar', 'cocktail_bar', 'sports_bar', 'night_club', 'nightclub',
    'brewery', 'brewpub', 'taproom', 'cidery', 'winery', 'distillery',
    'liquor_store', 'beer_store', 'wine_store', 'alcohol', 'wine',
    'cannabis_store', 'cannabis', 'tobacco_shop', 'tobacco', 'e_cigarette'), false)
) stored;

comment on column public.places.for_adults is
  'Not offered to follow under 18 (Follow 3): adults_only, or an adults'' kind. Postgres fills it; never written.';
comment on column public.places.adults_only is
  'Set by hand: the place''s own pages say 18+ or 21+. Its Events and News are kept from anyone under 18 (private.adults_only).';
