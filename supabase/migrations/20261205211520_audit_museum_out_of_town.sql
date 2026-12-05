-- Data audit 04 follow-ups (2026-12-05), Jesse's yes ("yes i agree to all"). The Stearns History Museum is in St. Cloud
-- and counts only for what it holds at St. Joseph's places (`home_only` in sources/st-joseph-mn.md; the writer now
-- skips the rest, sources/scripts/write_judged.py skip_reason).
-- Way back: the old values are in each line's comment.

-- Gingerbread Architecture, Dec 5, at Great River Children's Museum, St. Cloud: not St. Joseph's, the same case as
-- History Heist (20261205060132_audit_history_heist_out). Was status 'approved', review_reason null.
update public.club_events set status = 'rejected', review_reason = 'other'
 where id = '040cb83c-dec4-4c79-93b7-8d10e4df4147' and status in ('approved', 'pending');

-- Hops and History, Nov 19, is at Bad Habit Brewing, 25 College Ave N, St. Joseph (its Place row). The judge gave it the
-- museum's town, so it read "Bad Habit Brewing, St. Cloud" at the museum's Place with no spot. A correction is no move:
-- the moved trigger is off. Was location 'Bad Habit Brewing, St. Cloud', place_entry_id 'history-museum-stearns',
-- lat and lng null.
do $$
begin
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set location = 'Bad Habit Brewing', place_entry_id = 'bad-habit-brewing',
         lat = 45.56557, lng = -94.31863
   where id = 'a1471fdb-6b2c-45f0-8c5d-d6664992a12b';
  alter table public.club_events enable trigger club_events_moved;
end $$;
