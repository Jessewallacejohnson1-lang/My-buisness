-- Two facts put right (Jesse's yes, 2027-01-01).

-- The Newsleaders' page (BP app watch-every-place 94): 32 First Ave NW, St. Joseph is an old office. Its own page gives
-- only PO Box 5054, St. Cloud; two checks agreed on 2026-12-31. So no street, and its spot rounded to about a kilometre,
-- as publish_ask keeps a Place whose street isn't shown.
-- Undo: address '32 First Ave. NW , St. Joseph, MN 56374', lat 45.565181, lon -94.319956.
update public.places
   set address = null, lat = 45.57, lon = -94.32
 where entry_id = 'joseph-newsleaders-of-sartell-st-st-step' and address like '32 First Ave%';

-- SJU Hockey vs St. Scholastica, Dec 4 (BP app game-card 50): 1-1, and SJU won the shootout 1-0 (gojohnnies.com's
-- schedule: "T 1-1 (OT; SJU, 1-0)"). The game's own file has no word of a shootout, so it was kept as a draw. From now on
-- the morning's away_finals reads it from that schedule.
-- Undo: the same key set to null.
update public.club_events
   set live_score = live_score || '{"shootout": {"score": [1, 0], "who": "SJU"}}'
 where id = '85cda0cc-fa76-4d32-8142-9c33a79c9b18' and final_score = '{1,1}' and live_score->>'shootout' is null;
