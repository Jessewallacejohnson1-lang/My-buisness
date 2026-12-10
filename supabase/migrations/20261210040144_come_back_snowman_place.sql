-- Free Snowman Event for Kids (Dec 12) is at Great River Children's Museum, St. Cloud, as its location and map spot
-- say; its Place was the Newsleaders, the paper that listed it (BP app come-back 08; Jesse, 2026-12-09: "yes"). The
-- museum is no Place in the app, so the Event keeps its location line and spot and has no Place.
-- Undo: set place_entry_id back to 'joseph-newsleaders-of-sartell-st-st-step'.
update public.club_events set place_entry_id = null
 where id = '9f43138d-01d1-46c9-9a34-3558487ec1c4'
   and place_entry_id = 'joseph-newsleaders-of-sartell-st-st-step';
