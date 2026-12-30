-- True Freedom Physical Therapy's Apple Maps place id, the day its page was made (BP app watch-every-place 73,
-- host-page.md step 6; Town data loop, night of 2026-12-29). apple_maps.py match: the same name, 6 m from our spot.
-- Jeanne B's Tours, made the same night, has no Apple Maps place. Data only; touches the row only while it has none.
update public.places set apple_place_id = 'I22A897530F816489'
 where entry_id = 'true-freedom-physical-therapy' and apple_place_id is null;
