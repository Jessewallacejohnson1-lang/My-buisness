-- Data audit 2026-11-29, round two: the field fixes left out of 20261129135047 (Jesse's yes, 2026-11-29).
-- Ticket: BP app docs/plans/data-audit/issues/03 and 05.

-- PL-02: Omann Insurance (305 E Cedar St) beside 303 Cedar St E; the Joes at Memorial Park's pin.
-- The Joes' address, 28 3rd Ave NW, is already Memorial Park's (stjosephmn.gov facility page; FOX 9 Schneider Field).
update public.places set lat = 45.56777, lon = -94.31335 where entry_id = 'agency-insurance-omann';
update public.places set lat = 45.56532, lon = -94.32355 where entry_id = 'joes-joseph-st';

-- PL-03: the Abbey's own site gives 2900 Abbey Plaza, Collegeville (Jesse picked 2900).
update public.places set address = '2900 Abbey Plaza, Collegeville, MN 56321' where entry_id = 'saint-johns-abbey';

-- PL-09: Collegeville Orchards, Fri to Sun 11-5 through Nov 29 (its own site). The 09-01 start is a guess.
update public.places set hours = '{"mon": [], "tue": [], "wed": [], "thu": [], "fri": [["11:00", "17:00"]],
  "sat": [["11:00", "17:00"]], "sun": [["11:00", "17:00"]], "season": ["09-01", "11-29"]}'::jsonb
where entry_id = 'collegeville-orchards';

-- GM-02: River Lakes Arena is River Lakes' home rink (MSHSL ROCORI 491): the host goes first.
-- Titles by read_events.game_title with River Lakes as host; three already fit that rule and keep theirs.
update public.club_events set team_ids = array['river-lakes', team_ids[1]]
where id in ('d51d7fd0-43df-4255-8ba4-532dc2ca7e9a','6d90cd61-5c9e-47c1-b844-9f05e5b42609','29a9830b-2920-402c-825d-7f7622095c59',
             'cb9d3fff-244b-4a2a-950f-69817a497a22','bdfe6ed1-7d77-4a64-b0d9-3c1e662690bd')
  and team_ids[2] = 'river-lakes';
update public.club_events set title = 'River Lakes Girls Hockey vs Bemidji' where id = 'd51d7fd0-43df-4255-8ba4-532dc2ca7e9a';
update public.club_events set title = 'River Lakes Girls Hockey vs Buffalo' where id = 'bdfe6ed1-7d77-4a64-b0d9-3c1e662690bd';

-- GM-06: finals both teams' league pages give (score in team_ids order).
update public.club_events set final_score = array[8, 3] where id = 'cb9d3fff-244b-4a2a-950f-69817a497a22'
  and team_ids = array['river-lakes', 'detroit-lakes'];   -- River Lakes 8, Detroit Lakes 3 (MSHSL 491, 132)
update public.club_events set final_score = array[3, 2] where id = '4d2b5729-92ca-4151-8cf8-d625295fd7a5'
  and team_ids = array['anoka', 'st-cloud'];              -- Anoka 3, St. Cloud 2 (MSHSL 15, 635)
update public.club_events set final_score = array[2, 3] where id = '5c9d314d-20d2-4cbd-9741-ac7de7c979de'
  and team_ids = array['willmar', 'st-cloud'];            -- Willmar 2, St. Cloud 3 (MSHSL 621, 635)
update public.club_events set final_score = array[0, 11] where id = 'f44f34a9-e88d-40d8-ad96-817a3028f291'
  and team_ids = array['prairie-centre', 'sartell-sauk-rapids'];  -- Prairie Centre 0, Sartell-Sauk Rapids 11 (MSHSL 321, 504)

-- GM-04: SJU hosts DePauw in the NCAA third round (gojohnnies). Its logo comes from the logo-3d recipe.
insert into public.teams (id, name, short_name, nickname) values ('depauw', 'DePauw', 'DePauw', 'Tigers')
on conflict (id) do nothing;
update public.club_events set sport = 'Football', team_ids = array['saint-johns', 'depauw'], title = 'SJU Football vs DePauw'
where id = 'c5664415-4d45-40e9-82b1-58b3325a6567';

-- GM-05: the earlier St. Cloud games on Jan 9 and Jan 14 are JV (the league lists one varsity game each day, 1 PM and 7 PM).
update public.club_events set sport = 'Boys Hockey · JV', title = 'Roseau Boys Hockey vs St. Cloud · JV',
  description = 'JV boys hockey: Roseau hosts St. Cloud.'
where id = '740b4634-c0cc-4569-ade0-c3e6e48cc75c';
update public.club_events set sport = 'Boys Hockey · JV', title = 'Buffalo Boys Hockey vs St. Cloud · JV',
  description = 'JV boys hockey: Buffalo hosts St. Cloud.'
where id = 'b5f39ae8-7d7a-44e1-9691-9b811c858462';

-- GM-07: a wrestling quad meet, not a game; its made-up team goes.
update public.club_events set team_ids = null, sport = null, title = 'Sauk Rapids-Rice Wrestling Quad', status = 'approved'
where id = '693df12c-6a25-43d6-9813-3524492d950c';
delete from public.teams t where t.id = 'sauk-rapids-rice-wrestling-quad'
  and not exists (select 1 from public.club_events e where t.id = any(e.team_ids))
  and not exists (select 1 from public.team_activities a where t.id in (a.team_id, a.fielded_by, a.coop));

-- GM-08: Laundry Love's link names its nights (first and third Tuesdays, 5 to 8 p.m.).
update public.clubs set page_url = 'https://thecentralminnesotacatholic.org/benedictine-sisters-celebrate-catholic-sisters-week-with-laundry-love/'
where id = '53885668-4f6e-46ac-a660-e40ca58d01fc';
