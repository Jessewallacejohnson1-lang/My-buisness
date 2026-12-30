-- Six more games a lent gym's school hosted, each now the school from here that plays, as read_events.ours picks it
-- (Jesse's yes, 2026-12-29, BP app watch-every-place 83). River Lakes is ROCORI's, as its other JV games are.
-- Fixed by hand (source_name): The school only lends its gym; the host is a school that plays. Jesse's yes, 2026-12-29
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The school only lends its gym; the host is a school that plays. Jesse''s yes, 2026-12-29', jsonb_build_object('source_name', source_name)
  from public.club_events where id = '5c886d86-0c65-41af-86db-5d293f6ddda5';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_name = 'Royalton High School' where id = '5c886d86-0c65-41af-86db-5d293f6ddda5';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (source_name): The school only lends its gym; the host is a school that plays. Jesse's yes, 2026-12-29
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The school only lends its gym; the host is a school that plays. Jesse''s yes, 2026-12-29', jsonb_build_object('source_name', source_name)
  from public.club_events where id = 'e941e80e-c8a6-4f75-afb1-f6c25a112e72';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_name = 'ROCORI High School' where id = 'e941e80e-c8a6-4f75-afb1-f6c25a112e72';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (source_name): The school only lends its gym; the host is a school that plays. Jesse's yes, 2026-12-29
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The school only lends its gym; the host is a school that plays. Jesse''s yes, 2026-12-29', jsonb_build_object('source_name', source_name)
  from public.club_events where id = '76dcce6c-017d-41b7-9374-3d6480bd170e';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_name = 'ROCORI High School' where id = '76dcce6c-017d-41b7-9374-3d6480bd170e';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (source_name): The school only lends its gym; the host is a school that plays. Jesse's yes, 2026-12-29
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The school only lends its gym; the host is a school that plays. Jesse''s yes, 2026-12-29', jsonb_build_object('source_name', source_name)
  from public.club_events where id = '0ac62b29-a698-48b2-bbea-667daad0462c';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_name = 'Sartell High School' where id = '0ac62b29-a698-48b2-bbea-667daad0462c';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (source_name): The school only lends its gym; the host is a school that plays. Jesse's yes, 2026-12-29
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The school only lends its gym; the host is a school that plays. Jesse''s yes, 2026-12-29', jsonb_build_object('source_name', source_name)
  from public.club_events where id = '5a3c3aa5-7ed9-45b8-b778-0389722fa593';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_name = 'Sartell High School' where id = '5a3c3aa5-7ed9-45b8-b778-0389722fa593';
  alter table public.club_events enable trigger club_events_moved;
end $$;
-- Fixed by hand (source_name): The school only lends its gym; the host is a school that plays. Jesse's yes, 2026-12-29
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: The school only lends its gym; the host is a school that plays. Jesse''s yes, 2026-12-29', jsonb_build_object('source_name', source_name)
  from public.club_events where id = '0afade7e-f005-4cee-821d-975a754979a3';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set source_name = 'Sartell High School' where id = '0afade7e-f005-4cee-821d-975a754979a3';
  alter table public.club_events enable trigger club_events_moved;
end $$;
