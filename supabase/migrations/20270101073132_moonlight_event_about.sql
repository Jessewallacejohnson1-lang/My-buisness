-- The Moonlight Event's About held a line of SQL inside its sentence (BP app backlog 171; Jesse's yes, 2027-01-01).
-- Fixed by hand (description): database words stood inside the sentence; the words are as the Dec 31 fix meant them
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: database words stood inside the sentence; the words are as the Dec 31 fix meant them', jsonb_build_object('description', description)
  from public.club_events where id = '93caae35-555b-4e3a-8d04-c49ce53e3440';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set description = 'Walk 4.2 miles of lit trails by flashlight or headlamp, warm up at the bonfires with s''mores, and enjoy cookies and hot drinks while supplies last. Raffle prizes too. It is a hiking event if snow is not enough for skiing; the park posts an update by noon on Jan 8 about ski trails and equipment.' where id = '93caae35-555b-4e3a-8d04-c49ce53e3440';
  alter table public.club_events enable trigger club_events_moved;
end $$;
