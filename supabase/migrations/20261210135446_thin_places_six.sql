-- BP app thin-places 04: town-verify on the 6 Places thin-places 02 flagged (Jesse's yes, 2026-12-10). Proof:
-- BP app docs/plans/thin-places/assets/02-fill-first/still-thin.md. None has an Event or a follower.
-- Birchwood Electric: Closed. Its state electrical contractor licence ended by voluntary termination (expired
--   2024-02-29), its security licence in 2022, its website is gone. Apple Maps still lists it: hidden on Jesse's word.
-- K&A Autobody: moved to 1149 29th Ave NE, Sauk Rapids (same phone; its own Facebook page), outside the Town.
-- Avon Ag-Lime: the same business as Huls Bros Trucking (its state assumed name, same address and phone), which
--   stays; its name goes on that registry entry as an aka, as Insurance Advisors went into Mainstay (2026-11-18).
-- Undo one: a migration that empties its closed_at and apple_place_id.
update public.places set closed_at = now()
 where closed_at is null
   and id in ('27e4bd26-6a38-4c1a-bb00-42f885f0134d',   -- Birchwood Electric, Security and Home Technology
              '0b01ef2d-db2d-4253-8ec0-9b7d60f12ccf',   -- K&A Autobody
              '3677bb03-9587-4951-bf14-d068d3946eb5');  -- Avon Ag-Lime

-- Mortgages on Main stays: its St. Joseph office is at 303 Cedar St E (BBB lists M.O.M. St. Joseph, LLC there;
-- Google's listing there has a 2026-08-28 review), not 710 County Road 75. The pin is Apple Maps' point for the
-- office (45.567922, -94.312138; Google's is 4 m off). The Census geocoder and Apple's address search both read
-- "303 Cedar St E" as Cedar Ct E, 2 km east, so neither is used.
update public.places
   set address = '303 Cedar St E, St. Joseph, MN 56374', lat = 45.567922, lon = -94.312138
 where id = '56f21f83-3d64-4bd4-8c6a-a2cb5d1261f6';
