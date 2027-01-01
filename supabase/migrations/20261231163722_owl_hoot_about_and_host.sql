-- The Owl Hoot says what the night is, what it costs and who runs it (Jesse's yes, 2026-12-31). Its About was the City's
-- blurb with a bare link at the end; the City's own link goes to the Animal Tracking sign-up. Facts from
-- csbsju.edu/outdooru/events and the City's calendar, read 2026-12-31.
-- Fixed by hand (description, price, source_name, source_url, about_written_at, described_at): Outdoor U runs it and its own page lists it; the City's calendar only listed it first, with another walk's sign-up link.
do $$
begin
  insert into public.feed_judgments (event_id, title, read_as, outcome, why, was)
  select id, title, 'by hand', 'fixed', 'By hand: Outdoor U runs it and its own page lists it; the City''s calendar only listed it first, with another walk''s sign-up link.', jsonb_build_object('description', description, 'price', price, 'source_name', source_name, 'source_url', source_url, 'about_written_at', about_written_at, 'described_at', described_at)
  from public.club_events where id = 'eb3b6cb1-5190-492f-87ce-f3d54be1fa37';
  alter table public.club_events disable trigger club_events_moved;
  update public.club_events set description = 'Outdoor U''s naturalists lead a family evening all about owls. Learn about the twelve kinds found in Minnesota, the great horned owl among them, and how they live through all four seasons. There''s also an optional hike under the moon to call for the owls that live at Saint John''s and listen for them in the dark. It''s made for kids and adults, so bring the whole family. Sign-up is on Outdoor U''s page.', price = '$10, $25 a group; members and CSB+SJU students $5, member groups $20', source_name = 'CSB SJU Outdoor U', source_url = 'https://www.csbsju.edu/outdooru/events/', about_written_at = '2026-12-31T16:37:23Z', described_at = '2026-12-31T16:37:23Z' where id = 'eb3b6cb1-5190-492f-87ce-f3d54be1fa37';
  alter table public.club_events enable trigger club_events_moved;
end $$;
