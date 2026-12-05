-- Take-out, data audit 04 PH-03 (2026-12-05), under Jesse's standing yes for wrong Events in the Town feed.
-- History Heist Escape Room is held at the Stearns History Museum's own building in St. Cloud. The judge's area rule
-- (sources/models/judge.md, Jesse 2026-10-24) skips an event at a business's location in another town as not St.
-- Joseph's; the museum is in St. Joseph's registry only for the events it holds in St. Joseph. Two separate agent
-- checks agreed it does not belong. The six approved slots and their six pending copies go; nothing is kept.
-- Way back: set status back to 'approved' on the six approved ids below (the pending ones to 'pending').
update public.club_events set status = 'rejected', review_reason = 'other'
where place_entry_id = 'history-museum-stearns' and title ilike '%history heist%' and status in ('approved', 'pending')
  and id in ('6696ed76-5fa3-4419-bbb0-a91cfdb06e77', '8f6d0104-a867-4022-8e3f-069955124084',
             '77756373-50af-4153-806b-e6be0e08a79f', '4f03bc9e-ff52-4d3a-96e5-c8944b1c0c01',
             '10d1c4e3-bac8-414a-a0c4-b2c0d9624c94', 'be25eaff-d450-4f70-9275-b633015ba1ab',
             '8b446d6a-be73-42d4-b34e-99bc2c1e255c', '8a0804af-8b86-4c2f-98d0-2b24b4ead296',
             '386b1e4a-9a12-4069-9240-413fc994a87e', '9f21a2fe-438e-4c14-bc40-445ab6d55e99',
             'aab14002-be72-4799-bfaa-d254f34f2eea', 'f2e06212-2f96-4fc9-b02b-9ab2db27ea12');
