-- Morning report 2026-12-19. No Event or News taken out.
-- Jan 10 Sunday Mass (60b2c16e) and Liturgy of the Word for Children (6170f19c): the morning re-read moved both to
-- St. John the Baptist Parish Center, Collegeville. The Church of St. Joseph's own Church Center pages (176979618,
-- 229865557) name no other place ("Mass SJ, every Sunday"), and Jan 3, 17 and 24 stay at the church. Put back as
-- moved_from held, with the by-hand stamp (backlog 55) so the next re-read keeps it. A correction is no move: no
-- card says it moved and nobody is told.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed',
         'By hand: the church''s own page names no other place; every other Sunday is at the Church of St. Joseph.',
         jsonb_build_object('location', location)
  from public.club_events
  where id in ('60b2c16e-4de5-4b4a-8e16-667a33544dd5', '6170f19c-d98d-4bd8-b5ae-4bf42e269e51')
    and location = 'St. John the Baptist Parish Center, Collegeville';

  alter table public.club_events disable trigger club_events_moved;
  update public.club_events
     set location = 'Church of St. Joseph', lat = 45.56417, lng = -94.31874,
         place_entry_id = 'church-jospehs-st', moved_at = null, moved_from = null
   where id in ('60b2c16e-4de5-4b4a-8e16-667a33544dd5', '6170f19c-d98d-4bd8-b5ae-4bf42e269e51')
     and location = 'St. John the Baptist Parish Center, Collegeville';
  alter table public.club_events enable trigger club_events_moved;
end $$;

-- event-times check (morning 2026-12-19), each against its host's own page:
-- Live Music: Steel Rail (033e8dac): Sal's page says Sal's Bar & Grill; the Event had the spot but no place name.
-- Free Holiday Movies at Quarry Cinema (5627b2a7): quarrycinema.com says "Showtime: 10am"; the Event said all day.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Sal''s own event page names Sal''s Bar & Grill.',
         jsonb_build_object('location', location)
  from public.club_events where id = '033e8dac-7181-48af-a8c4-12932b16b0f3' and location is null;
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Quarry Cinema''s page says Showtime: 10am.',
         jsonb_build_object('start_time', start_time)
  from public.club_events where id = '5627b2a7-af25-4f83-a09a-6f4a2d122787' and start_time is null;

  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set location = 'Sal''s Bar'
   where id = '033e8dac-7181-48af-a8c4-12932b16b0f3' and location is null;
  update public.club_events set start_time = '10 AM'
   where id = '5627b2a7-af25-4f83-a09a-6f4a2d122787' and start_time is null;
  alter table public.club_events enable trigger club_events_moved;
end $$;
