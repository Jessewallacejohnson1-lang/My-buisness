-- The Park Board's Dec 28 and Jan 25 meetings are at the St. Joseph Government Center, 75 Callaway Street East: the
-- Dec 28 agenda says so for both (stjosephmn.gov/AgendaCenter/ViewFile/Agenda/_12282026-552). With no place they sat at the
-- City's own entry and their cards showed its logo (BP app logo-cutouts 12; Jesse's yes 2026-12-27).
-- Back: set location = null, place_entry_id = 'city-of-st-joseph' on the same two ids.
update public.club_events
   set location = 'St. Joseph Government Center', place_entry_id = 'st-joseph-government-center',
       lat = 45.56179, lng = -94.31603
 where id in ('aecb43c6-aef4-45a4-9239-b69ac8c7c3f0', '3fa80f2b-8bd1-44a1-9fa8-8d73b5a622f3')
   and title = 'Park Board Meeting' and location is null;
