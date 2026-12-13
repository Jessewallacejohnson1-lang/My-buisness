-- Jesse's yes, 2026-12-13 (morning report questions 1-3).
-- 1. The Magic of Motown (Feb 13): back to Humphrey Auditorium. Its tickets page (tickets.csbsju.edu) and
--    Moxie Events' Facebook event both say "Stephen B. Humphrey"; the watch moved it to the Great Hall on Dec 12.
update public.club_events
   set location = 'Humphrey Auditorium, Collegeville', moved_at = null, moved_from = null
 where id = '498853ef-abe1-4347-8531-e258f658660c';
-- 2. PY Fusion & PJs (Dec 29): KPower's flyer says "LOCATION: Sartell" (the map spot is already Sartell's).
update public.club_events
   set location = 'KPower Yoga, Sartell'
 where id = 'ced62e92-ad2a-47a9-94cc-85d76423b8ff';
-- 3. Olivet is now the University of Olivet (olivetcomets.com): its red "UO" is its own initials.
update public.teams
   set school_name = 'University of Olivet', nickname = 'Comets',
       aliases = array_append(aliases, 'University of Olivet')
 where id = 'olivet';
