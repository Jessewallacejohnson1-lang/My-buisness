-- Fixed by hand (description): SJU's schedule has it in Plymouth, Wis., ground that is neither team's (BP app backlog 177)
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: SJU''s schedule has it in Plymouth, Wis., ground that is neither team''s (BP app backlog 177)', jsonb_build_object('description', description)
  from public.club_events where id = '3dc83e78-f88c-4a44-8c19-64b7612a4b1c';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set description = 'Wrestling: Saint John''s and UW-Platteville play.' where id = '3dc83e78-f88c-4a44-8c19-64b7612a4b1c';
  alter table public.club_events enable trigger club_events_moved;
end $$;
