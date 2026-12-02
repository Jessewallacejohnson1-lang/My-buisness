-- The wrong facts the second Event check found (BP app docs/plans/watch-every-place/issues/53), Jesse's yes 2026-11-29.
-- The readers' own fixes are on the same branch (fix/event-check-53), so a morning re-read keeps these values.
-- The moved trigger is off around the place changes: a correction is no move.
-- Roll back: the old values are in the ticket's Progress (2026-11-29).

do $$
begin
  alter table public.club_events disable trigger club_events_moved;

  -- Place: the paper says "St. Mary, Help of Christians Parish – St. Augusta, 24588 Co Rd 7"; its GEO (Census 5 m off).
  update public.club_events set location = 'St. Mary, Help of Christians Parish, St. Augusta', lat = 45.4799, lng = -94.15354
   where id in ('839f1f3c-64e6-4657-9a82-66e6a2737817', '74703e72-2ec5-4037-87e3-005bf616ff7b',
                '09622415-1126-4c4a-81f8-9861620da5c7');   -- the parish musical, Dec 4, 5, 6

  -- Electri-City is at the Children's Museum (the co-op's post and the museum's own page), 110 8th Ave S.
  update public.club_events set location = 'Great River Children''s Museum, St. Cloud', lat = 45.5586, lng = -94.16056,
         price = '$14, members free; first 250 guests $2 off', about_written_at = now(), described_at = now(),
         description = 'Hands-on science of electricity, light and energy, with stations and demos here for this day only: meter magic, energy bikes that light LED bulbs, a live energy safety demo, potato power circuits and lineman dress-up. Put on with Stearns Electric Association and Great River Energy.'
   where id = '0cc38d2f-b749-4061-8b95-ff743d88a367';   -- Dec 5

  alter table public.club_events enable trigger club_events_moved;
end $$;

-- Price cut at 60 letters: whole now (the limit is 100).
update public.club_events set price = '$15 adults 18+, $10 children 6-17, under 5 free'
 where id = '09622415-1126-4c4a-81f8-9861620da5c7';
update public.club_events set price = 'Free will offering accepted; optional meal at the monastery is $12'
 where id = '9b351142-401e-4457-9ab0-5b8b82bcd53e';   -- Spiritual R & R Day, Jan 28
update public.club_events set price = '$80, includes meals and overnight accommodations; scholarships available upon request'
 where id = '93724baa-4821-422c-9f53-83d09276e624';   -- Vessels of Verse, Feb 19
-- The race page (RunSignup) says "$33.05 incl. $3.05 Fee".
update public.club_events set price = '$33.05 incl. $3.05 fee; $10 off with a CSBSJU email'
 where id = '80228789-5ea0-4d9a-87a5-0d6ead9bd164';   -- Snowflake Shuffle 5K, Dec 5

-- The host's own page (spirit929.com): "Spirit 92.9 is hosting", "$10 each". Its About was the paper's text pasted whole.
update public.club_events set source_name = 'Spirit 92.9', price = '$10', about_written_at = now(), described_at = now(),
       description = 'An evening of encouragement, hope and practical support for anyone grieving through the holidays: the death of a loved one, the end of a relationship, a lost job or declining health. Deb Hadley and Denise Hadley each give a talk, with a short break between. Resource partners are in the lobby before it starts. No food is served; the first 200 tickets come with a prayer journal.'
 where id = '14584399-015c-4613-b04a-06952e50d45c';   -- Holiday Hope Event, Dec 8
update public.club_events set about_written_at = now(), described_at = now(),
       description = 'A bouja fundraiser for Holy Spirit Church. Buy bouja tickets ahead at the church office or the Boot Shack on Roosevelt Road.'
 where id = 'c6fed3c6-0f67-449a-9c00-b4d5e5194910';   -- Holy Spirit Bouja, Dec 6

-- Who it's for: Bound says "Middle School" for these; Sartell's Math League is varsity, not a family Event.
update public.club_events set interests = array['live_music', 'middle_school'], title = 'Christmas Choir Concert · MS'
 where id = '1e34dc01-0316-4f20-bb21-2f278a950764';   -- Cathedral, Dec 7
update public.club_events set interests = array['games', 'middle_school'], title = 'Tech Robotics Meet · MS'
 where id = '30feb803-9d94-484a-a297-83dd37c041b8';   -- Jan 23
update public.club_events set interests = array['games', 'middle_school'], title = 'Knowledge Bowl Meet · MS'
 where id = '8ec4dd8d-2220-4df3-9102-ead4ac26cdeb';   -- Nov 30
update public.club_events set interests = array['watch_sports', 'middle_school']
 where id = '2036f9ae-6552-4f3d-8a93-af14ed5bf10c';   -- Brainerd Nordic Skiing Invitational · MS, Dec 29
update public.club_events set interests = array['games', 'high_school']
 where id = 'f86aee34-80f9-4561-a00f-0dd53dafef0f';   -- Math League Meet, Dec 7

-- Title: Bound says "Robotics: Competition".
update public.club_events set title = 'Robotics Competition',
       description = 'A robotics competition on Cathedral High School''s Bound schedule.'
 where id = '2dbe3421-ece5-410f-9374-05149a05b891';   -- Dec 12

-- Take-outs (Jesse's standing yes).
-- Cathedral's Granite Ridge "High Kick V", Dec 17 6:30 PM, is the same night as its Conference Kick. Kept: 65558a78.
update public.club_events set status = 'rejected', review_reason = 'other'
 where id = '4e0074eb-1d17-4fab-a79f-00cfb55524b2';
-- "Middle School Choir" at 8:15 AM on a school day, no About: a class, not an Event. Its Dec 7 concert stays (1e34dc01).
update public.club_events set status = 'rejected', review_reason = 'not_event'
 where id in ('712ac6f4-ced5-4ecb-aa90-679f5a22bb28', 'ec13eadb-60a7-45a6-a961-02b8ca8ea3c1');   -- Dec 3, 4
