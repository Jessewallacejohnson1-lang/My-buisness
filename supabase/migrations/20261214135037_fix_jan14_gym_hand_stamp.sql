-- Jan 14 boys 7th, SRR at North JH (028444df): Bound's game page says the Lower Gym, North JH's iCal the Upper Gym.
-- 20261213225941 set the Lower Gym by hand; the Dec 14 morning re-read of the iCal put the Upper Gym back (BP app
-- backlog 55). A hand fix now leaves the feed judge's stamp: a `fixed` feed_judgments row whose `was` holds the value
-- the source gives, so writer_wins keeps the fix while the source still says it, and lets a real move through.
-- `read_as` 'by hand' never matches a judge's fingerprint, so the judges still read the Event.
-- Each line holds only while the source's value is still there.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Bound''s game page says the Lower Gym (BP app backlog 55).',
         jsonb_build_object('location', location)
  from public.club_events
  where id = '028444df-8b5b-49a2-af38-cd8bcba18f5f' and location = 'North Junior High School Upper Gym';

  -- A correction is no move: no card says it moved and nobody is told.
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set location = 'North Junior High School Lower Gym'
  where id = '028444df-8b5b-49a2-af38-cd8bcba18f5f' and location = 'North Junior High School Upper Gym';
  alter table public.club_events enable trigger club_events_moved;
end $$;
