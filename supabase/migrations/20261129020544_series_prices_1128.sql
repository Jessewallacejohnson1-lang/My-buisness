-- A Sisters' program fee is the whole series' fee (BP app docs/plans/watch-every-place/issues/54). Waits for Jesse's yes.
-- On sbm.osb.org one sign-up form serves every date of a series and asks one "Registration Fee": the Lenten Sacred Pause's
-- form shows "Price: $60.00" (virtual) and "Price: $100.00" (in person), the Feb 16 Pope Leo program's "Price: $15.00", with
-- no date to pick. The one program priced per session says so ("Fee: $5 per session ($15 for all three sessions)") and asks
-- "How many sessions are you attending?". These three rows show the fee as one day's; their sister rows already say
-- "for the series". A correction is no move: the moved trigger stays off.
--
-- Roll back: set each price below back to the value in its comment.
do $$
begin
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set price = '$100 for the series'
   where id = '5e8fb2c9-3964-4bdf-b27e-0bd19e101d6f' and price = '$100';   -- Lenten Sacred Pause • In Person, Feb 11
  update public.club_events set price = '$60 for the series'
   where id = 'b62aedf1-ffda-497c-8578-670056615b83' and price = '$60';    -- Lenten Sacred Pause (virtual), Feb 17
  update public.club_events set price = '$15 for the series'
   where id = '3983d440-3c7f-4731-808f-1cb44bf56734' and price = '$15';    -- Pope Leo's "Magnificent Humanity", Feb 16
  alter table public.club_events enable trigger club_events_moved;
end $$;
