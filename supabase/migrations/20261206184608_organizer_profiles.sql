-- Organizers' profiles, first part (BP app docs/plans/business-accounts, ticket 08; Jesse, 2026-12-06: "yes to all
-- three": each Organizer gets a registry entry, and its profile goes live once two separate agent checks agree).
--
-- Each of the 19 Organizers with no registry id gets the one its new registry entry carries (sources/st-joseph-mn.md,
-- "# Organizers"), so its logo and photos attach as a Place's do, and its source name names that entry
-- (`host_entries`, the card's logo mark). Links: only those two separate checks both found. About: word for word from
-- the Organizer's own site, both checks citing it and the page read again here (4 of 19). Logos and photos come later.

update public.town_pages set entry_id = 'joetown-winterwalk-festival', links = '[]'::jsonb, about = about where town = 'st-joseph-mn' and slug = 'joetown-winterwalk-festival' and organizer;
update public.town_pages set entry_id = 'the-hero-and-the-villain', links = '[{"kind": "facebook", "url": "https://www.facebook.com/herovillainmusic/"}]'::jsonb, about = about where town = 'st-joseph-mn' and slug = 'the-hero-and-the-villain' and organizer;
update public.town_pages set entry_id = 'run-beer-repeat-saint-cloud', links = '[]'::jsonb, about = about where town = 'st-joseph-mn' and slug = 'run-beer-repeat' and organizer;
update public.town_pages set entry_id = 'st-cloud-symphony-orchestra', links = '[{"kind": "website", "url": "https://stcloudsymphony.com/"}, {"kind": "facebook", "url": "https://www.facebook.com/StCloudSymphony"}]'::jsonb, about = 'The mission of the St. Cloud Symphony Orchestra is to present high-quality performances of music and educational outreach activities to Central Minnesota, encourage participation by local and area musicians, and further the understanding and appreciation of music.' where town = 'st-joseph-mn' and slug = 'st-cloud-symphony-orchestra' and organizer;
update public.town_pages set entry_id = 'central-minnesota-americana-music-venues', links = '[]'::jsonb, about = about where town = 'st-joseph-mn' and slug = 'central-minnesota-americana-music-venues' and organizer;
update public.town_pages set entry_id = 'stma-youth-hockey-association', links = '[{"kind": "website", "url": "https://www.stmayha.org/"}, {"kind": "facebook", "url": "https://www.facebook.com/STMAYouthHockey/"}, {"kind": "instagram", "url": "https://www.instagram.com/stmayha"}]'::jsonb, about = about where town = 'st-joseph-mn' and slug = 'stma-youth-hockey-association' and organizer;
update public.town_pages set entry_id = 'moxie-events', links = '[{"kind": "facebook", "url": "https://www.facebook.com/mymoxieevents/"}]'::jsonb, about = about where town = 'st-joseph-mn' and slug = 'moxie-events' and organizer;
update public.town_pages set entry_id = 'minnesota-center-chorale', links = '[{"kind": "facebook", "url": "https://www.facebook.com/mncenterchorale/"}]'::jsonb, about = about where town = 'st-joseph-mn' and slug = 'minnesota-center-chorale' and organizer;
update public.town_pages set entry_id = 'macdowell-male-chorus', links = '[{"kind": "website", "url": "https://www.macdowellchorus.com/"}]'::jsonb, about = about where town = 'st-joseph-mn' and slug = 'macdowell-male-chorus' and organizer;
update public.town_pages set entry_id = 'tvf-mn', links = '[{"kind": "website", "url": "https://tvfmn.org/"}]'::jsonb, about = 'Traditional Values Foundation (TVF MN) is an official IRS designated 501(c)(3) nonprofit organization.' where town = 'st-joseph-mn' and slug = 'traditional-values-foundation' and organizer;
update public.town_pages set entry_id = 'great-river-chorale', links = '[{"kind": "website", "url": "https://greatriverchorale.org/"}, {"kind": "facebook", "url": "https://www.facebook.com/greatriverchorale/"}]'::jsonb, about = about where town = 'st-joseph-mn' and slug = 'great-river-chorale' and organizer;
update public.town_pages set entry_id = 'chamber-music-society-of-saint-cloud', links = '[{"kind": "website", "url": "https://chambermusicstcloud.org/"}, {"kind": "facebook", "url": "https://www.facebook.com/p/Chamber-Music-Society-of-Saint-Cloud-100063669725071/"}]'::jsonb, about = 'The Chamber Music Society of St. Cloud presents top professional chamber music groups from around the country and around the world. The goal of CMS is to foster appreciation and enjoyment of chamber music in Central Minnesota.' where town = 'st-joseph-mn' and slug = 'chamber-music-society-of-saint-cloud' and organizer;
update public.town_pages set entry_id = 'trivia-mafia', links = '[{"kind": "website", "url": "https://triviamafia.com/"}, {"kind": "facebook", "url": "https://www.facebook.com/triviamafia"}, {"kind": "instagram", "url": "https://www.instagram.com/triviamafia"}]'::jsonb, about = about where town = 'st-joseph-mn' and slug = 'trivia-mafia' and organizer;
update public.town_pages set entry_id = 'jindo-music-bingo', links = '[]'::jsonb, about = about where town = 'st-joseph-mn' and slug = 'jindo-music-bingo' and organizer;
update public.town_pages set entry_id = 'paint-and-sip-minnesota', links = '[]'::jsonb, about = about where town = 'st-joseph-mn' and slug = 'paint-and-sip-minnesota' and organizer;
update public.town_pages set entry_id = 'stone-road', links = '[{"kind": "website", "url": "https://stoneroadband.com/"}, {"kind": "facebook", "url": "https://www.facebook.com/stoneroadbandrocks/"}, {"kind": "instagram", "url": "https://www.instagram.com/stoneroadbandrocks/"}]'::jsonb, about = about where town = 'st-joseph-mn' and slug = 'stone-road' and organizer;
update public.town_pages set entry_id = 'nordic-ski-club-of-central-minnesota', links = '[{"kind": "facebook", "url": "https://www.facebook.com/CentralMNNordicSkiClub/"}]'::jsonb, about = about where town = 'st-joseph-mn' and slug = 'nordic-ski-club-of-central-minnesota' and organizer;
update public.town_pages set entry_id = '13th-senate-district-dfl', links = '[{"kind": "facebook", "url": "https://www.facebook.com/MNSD13DFL"}]'::jsonb, about = about where town = 'st-joseph-mn' and slug = '13th-senate-district-dfl' and organizer;
update public.town_pages set entry_id = 'minnesota-prescribed-fire-council', links = '[{"kind": "website", "url": "https://www.mnprescribedfire.org/"}, {"kind": "facebook", "url": "https://www.facebook.com/minnesotarxfire/"}]'::jsonb, about = 'The mission of the Minnesota Prescribed Fire Council is to promote and expand the safe and beneficial use of prescribed fire.' where town = 'st-joseph-mn' and slug = 'minnesota-prescribed-fire-council' and organizer;

insert into public.host_entries (name, entry_id) values
  ('JoeTown WinterWalk Festival', 'joetown-winterwalk-festival'),
  ('The Hero and The Villain', 'the-hero-and-the-villain'),
  ('Run Beer Repeat - Saint Cloud', 'run-beer-repeat-saint-cloud'),
  ('St. Cloud Symphony Orchestra', 'st-cloud-symphony-orchestra'),
  ('Central Minnesota Americana Music Venues', 'central-minnesota-americana-music-venues'),
  ('STMA Youth Hockey Association', 'stma-youth-hockey-association'),
  ('Moxie Events', 'moxie-events'),
  ('Minnesota Center Chorale', 'minnesota-center-chorale'),
  ('MacDowell Male Chorus', 'macdowell-male-chorus'),
  ('TVF MN', 'tvf-mn'),
  ('Great River Chorale', 'great-river-chorale'),
  ('Chamber Music Society of Saint Cloud', 'chamber-music-society-of-saint-cloud'),
  ('Trivia Mafia', 'trivia-mafia'),
  ('Jindo Music Bingo - Minnesota Events & Community', 'jindo-music-bingo'),
  ('Paint & Sip Minnesota', 'paint-and-sip-minnesota'),
  ('Stone Road', 'stone-road'),
  ('Nordic Ski Club of Central Minnesota', 'nordic-ski-club-of-central-minnesota'),
  ('13th Senate District DFL', '13th-senate-district-dfl'),
  ('Minnesota Prescribed Fire Council', 'minnesota-prescribed-fire-council')
on conflict (name) do nothing;
