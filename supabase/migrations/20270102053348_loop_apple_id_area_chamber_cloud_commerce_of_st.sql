-- St. Cloud Area Chamber of Commerce's Apple Maps id, so the morning's closed check covers its page (BP app
-- watch-every-place 99). apple_maps.py match: the same name, 6 m from our point.
-- Undo: update public.places set apple_place_id = null where entry_id = 'area-chamber-cloud-commerce-of-st';
update public.places set apple_place_id = 'I1291E5F657271112'
 where entry_id = 'area-chamber-cloud-commerce-of-st' and apple_place_id is null;
