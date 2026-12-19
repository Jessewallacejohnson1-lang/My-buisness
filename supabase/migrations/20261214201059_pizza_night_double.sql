-- Dec 14 Pizza Night doubled: Krewe's "Flour & Flower Pizza Night" (from JoeTown's Instagram) is the bakery's own
-- Monday pizza night. Flour & Flower's page: order online, pick up, then eat it at home or at Krewe, which opens
-- its bar. Kept: 7c530fce-f298-4863-ad97-a5fcebe918d9 (Flour & Flower's own, its Pizza Night Schedule graphic).
-- Krewe's line about eating there moves onto the copy kept, and onto Dec 28 (69d1418e), which says the same.
update public.club_events set status = 'rejected', review_reason = 'other'
where id = '1c9f53e5-95b6-4d08-9561-c645135f05b3';
update public.club_events set description = 'Pizza night is back. Online ordering opens the evening before, and you can call 320-557-0170 or order online for curbside pickup. Take your pizza home, or eat it at Krewe, which opens its bar for pizza night.'
where id in ('7c530fce-f298-4863-ad97-a5fcebe918d9', '69d1418e-5970-499b-a7e8-dfcf1d670e7a');
