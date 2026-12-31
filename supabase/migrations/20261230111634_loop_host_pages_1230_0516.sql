-- A page for each host with coming Events and none (2026-12-30; BP app watch-every-place 73; Jesse, 2026-12-28:
-- "yes do all four strictly"). Two blind agents agreed on each part below; a part that split stays empty.
-- Written by BP app town-data-loop host_page.py. Logos and photos follow. Data only.

insert into public.town_pages (town, slug, name, kind, source_name, organizer, entry_id, links, about) values
  ('st-joseph-mn', 'pacesetter-sports', 'Pacesetter Sports', 'Youth sports tournaments', 'Pacesetter Sports', true, 'pacesetter-sports', '[{"kind": "website", "url": "https://www.pacesettersports.net/"}]'::jsonb, 'Pacesetter Sports has run basketball and volleyball camps and tournaments in Minnesota, North Dakota, South Dakota, Iowa and Wisconsin since 1980. Youth teams in grades 4 to 9 play its region playoffs for a place in the Great Five-State Championships at the Target Center in Minneapolis. It also holds the Top 100 Expo Showcase and a varsity Sweet 16 at St. Ben''s, and publishes Minnesota Basketball News.')
on conflict (town, slug) do nothing;

insert into public.host_entries (name, entry_id) values ('Pacesetter Sports', 'pacesetter-sports') on conflict (name) do nothing;

-- How the two agents answered.
insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split) values
  ('host_page', 'pacesetter-sports|is_the_host', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'pacesetter-sports|page_kind', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'pacesetter-sports|spot', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'pacesetter-sports|about', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'pacesetter-sports|links', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'pacesetter-sports|logo', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'pacesetter-sports|photo', 'both', '[true, true]'::jsonb, 0, 'true', false);
