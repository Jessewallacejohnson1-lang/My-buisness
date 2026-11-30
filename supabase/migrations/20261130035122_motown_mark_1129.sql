-- "The Magic of Motown", Feb 13: putting it back at Humphrey (20261130031930) set a new moved mark.
-- It never moved (Humphrey was its place before Nov 23's mistake); clear the mark.
update public.club_events set moved_at = null, moved_from = null
 where id = '498853ef-abe1-4347-8531-e258f658660c' and moved_at is not null;
