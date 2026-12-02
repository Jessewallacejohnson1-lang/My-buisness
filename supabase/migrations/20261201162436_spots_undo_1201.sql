-- spots.py --maps on the Mac (BP app codebase-health-3 03, Dec 1) set 220 spots; 6 were wrong and 2 were lost:
-- "Heritage Hall" (St. Joseph, Dec 4) went to a Heritage Hall 107 km away, "Shawnee, Kan." to a point in Minnesota,
-- and two Delano rows lost theirs. Each goes back to what it was before the run.

update public.club_events set lat = 45.56557, lng = -94.31863 where id = '369290a6-1cb2-461f-a101-07c463702a3a'; -- Parish Craft Sale and Turkey Meal | Heritage Hall
update public.club_events set lat = 45.56557, lng = -94.31863 where id = 'c01f02db-5da4-40e6-96ce-a6ebf409dbf9'; -- Kids' Crafts with Magnifi Financial | Heritage Hall
update public.club_events set lat = 45.56557, lng = -94.31863 where id = 'f0d31941-8eda-4c36-a57e-b1729921b450'; -- Harp Ensemble | Heritage Hall
update public.club_events set lat = 45.04517, lng = -93.77845 where id = '8f73b4f7-1464-4b3e-9edb-a325aee55b46'; -- Delano Dance Invite | Delano High School TAC
update public.club_events set lat = 45.04517, lng = -93.77845 where id = '127decf4-b294-4cfb-aa94-320d5d5e64ef'; -- Wrestling Quad · C-squad | Delano High School Gym
update public.club_events set lat = null, lng = null where id = '90e56b43-e13c-41c3-9c43-1a0e96757b31'; -- SJU Baseball vs Buena Vista | Shawnee, Kan.
update public.club_events set lat = null, lng = null where id = '99d96a96-aa54-4b10-b191-650d95add30e'; -- SJU Baseball vs Buena Vista | Shawnee, Kan.
update public.club_events set lat = null, lng = null where id = 'a9599835-0dfb-4c9b-ac0a-76fb50e2fa82'; -- SJU Baseball vs Buena Vista | Shawnee, Kan.
