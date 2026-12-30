-- Three games in a school's lent gym named that school as host; each names the team from here that plays (Jesse's yes, 2026-12-29,
-- BP app watch-every-place 83). The place stays the gym's.
-- Fixed by hand (source_name, source_url): The school only lends its gym; the host is the team that plays. Jesse's yes, 2026-12-29
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The school only lends its gym; the host is the team that plays. Jesse''s yes, 2026-12-29', jsonb_build_object('source_name', source_name, 'source_url', source_url)
  from public.club_events where id = '2d088fea-752a-414e-8185-30327206f8b5';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_name = 'ROCORI High School', source_url = 'https://www.mshsl.org/group/491/full-schedule' where id = '2d088fea-752a-414e-8185-30327206f8b5';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (source_name, source_url): The school only lends its gym; the host is the team that plays. Jesse's yes, 2026-12-29
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The school only lends its gym; the host is the team that plays. Jesse''s yes, 2026-12-29', jsonb_build_object('source_name', source_name, 'source_url', source_url)
  from public.club_events where id = '134b7649-9cdd-42f6-ae8f-f0d88f321f1f';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_name = 'Albany High School', source_url = 'https://www.mshsl.org/group/8/full-schedule' where id = '134b7649-9cdd-42f6-ae8f-f0d88f321f1f';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (source_name, source_url): The school only lends its gym; the host is the team that plays. Jesse's yes, 2026-12-29
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The school only lends its gym; the host is the team that plays. Jesse''s yes, 2026-12-29', jsonb_build_object('source_name', source_name, 'source_url', source_url)
  from public.club_events where id = 'd704222d-7880-428e-8da9-be86f0319499';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_name = 'Holdingford High School', source_url = 'https://www.mshsl.org/group/246/full-schedule' where id = 'd704222d-7880-428e-8da9-be86f0319499';
  alter table public.club_events enable trigger club_events_moved;
end $$;
