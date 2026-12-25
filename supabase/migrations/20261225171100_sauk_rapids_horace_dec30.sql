-- The one varsity game of the Breakdown Granite City Classic the app lacked (BP app watch-every-place 68; Jesse's yes,
-- 2026-12-25). The tournament's page and its Dec 23 schedule list it at 1:15 PM at St. Cloud State; the school's Bound
-- calendar does not have it. The columns are its sister game's, Montevideo vs Sauk Rapids (db4ad594), the day before.
insert into public.club_events (status, kind, title, event_date, start_time, all_day, location, lat, lng, description,
  source_name, source_url, source_uid, category, interests, shows_from, place_entry_id, sport, team_ids, activity_team,
  activity_name, what, importance, followers_only)
select 'approved', 'event', 'West Fargo Horace Boys Basketball vs Sauk Rapids', '2026-12-30', '1:15 PM', false,
  'St Cloud State University Halenbeck Hall', 45.54895, -94.1528,
  'Varsity boys basketball: West Fargo Horace and Sauk Rapids-Rice play.', 'Sauk Rapids-Rice High School',
  'https://breakdownsportsusa.com/granite-city-classic/', 'hand:granite-city-classic:2026-12-30:west-fargo-horace|sauk-rapids-rice',
  'watch_sports', '{watch_sports,high_school}', '2026-12-16', 'sauk-rapids-rice-high-school', 'Boys Basketball',
  '{west-fargo-horace,sauk-rapids-rice}', 'sauk-rapids-rice', 'Basketball, Boys', 'Basketball game', 3, false
-- Only where the live rows are: its JV game that day stands for them. The database stories run this on an empty copy.
where exists (select 1 from public.club_events where id = '0063cda5-346b-494c-9922-39423b6955f2')
  and not exists (select 1 from public.club_events where event_date = '2026-12-30' and status = 'approved'
  and sport = 'Boys Basketball' and team_ids @> '{west-fargo-horace,sauk-rapids-rice}')
on conflict on constraint club_events_source_uid_key do nothing;
