-- Feed judge differs, 2026-11-29 morning report; Jesse: "yes i agree".

-- "The Magic of Motown", Feb 13: csbsju.edu/fine-arts/performances says "Stephen B Humphrey Theater". A re-read on Nov 23
-- moved it to the Abbey by mistake; back to where it was, with no moved mark.
update public.club_events
   set location = 'Stephen B. Humphrey Auditorium, Collegeville', place_entry_id = 'sju',
       lat = 45.5808, lng = -94.39328, moved_at = null, moved_from = null
 where id = '498853ef-abe1-4347-8531-e258f658660c'::uuid;

-- "The Trobec's Express", all four nights: the ticket page says "Boarding: 5:45 PM sharp", returns by 8:30 PM.
-- The start may go back to 6 PM when the ticket page is next read (its date list says 6:00 PM), so the About says it too.
update public.club_events
   set start_time = '5:45 PM',
       description = description || ' Boarding is at 5:45 PM sharp; back by 8:30 PM.'
 where source_url = 'https://buytickets.at/trobecsbusservice/2542539' and status = 'approved'
   and event_date >= '2026-11-29' and description not like '%Boarding is at 5:45%';
