-- Data audit 05 (Jesse's yes to all, 2026-12-04). Each change below: two separate agent checks agreed on 2026-12-05.

-- GM-06: varsity finals the 15-minute check never got, read from both teams' league schedules: scores posted after its
-- two days, and Bound's away games. From here on morning.py's league_finals saves them each morning.
update public.club_events set final_score = array[3, 2] where id = 'd20029a8-4020-46cf-9eb5-fa97284ceec7' and final_score is null;  -- 2026-11-24 Girls Hockey vs Litchfield-Dassel-Cokato
update public.club_events set final_score = array[5, 4] where id = 'e9c9784c-dbc2-471e-8343-b22fdb0d4d8d' and final_score is null;  -- 2026-11-25 Roseville Boys Hockey vs St. Cloud
update public.club_events set final_score = array[3, 3] where id = '6824d7a4-0e9f-4caf-9984-7803c39958d5' and final_score is null;  -- 2026-11-27 Rogers Hockey vs North Wright County
update public.club_events set final_score = array[1, 4] where id = 'bce41d38-46f0-4f4a-98a7-82eb72214e67' and final_score is null;  -- 2026-11-27 St. Cloud Girls Hockey vs Hopkins-Park
update public.club_events set final_score = array[2, 3] where id = '00a65831-eb58-4c8b-9a1f-e58e61b5b3aa' and final_score is null;  -- 2026-11-28 Girls Hockey vs North Wright County
update public.club_events set final_score = array[9, 3] where id = '42a585f1-b742-4230-beb1-05f012a91fd6' and final_score is null;  -- 2026-11-28 Rogers Girls Hockey vs Hopkins-Park
update public.club_events set final_score = array[85, 48] where id = 'da9c5705-3ed4-4f5f-9d15-c27ba21153e5' and final_score is null;  -- 2026-12-01 Alexandria Girls Basketball vs St. Cloud
update public.club_events set final_score = array[3, 4] where id = '0efa4094-8d90-41f3-8ee2-86a2ba4821c5' and final_score is null;  -- 2026-12-01 Willmar Girls Hockey vs River Lakes
update public.club_events set final_score = array[69, 76] where id = '2f230ab6-b213-49ed-a03d-696ca9411e14' and final_score is null;  -- 2026-12-01 Kimball Girls Basketball vs Foley
update public.club_events set final_score = array[1, 5] where id = '29124f28-d5d2-450f-b322-b4f0304d980a' and final_score is null;  -- 2026-12-01 River Lakes Boys Hockey vs Willmar
update public.club_events set final_score = array[70, 55] where id = '31ea0ba3-8e48-4a99-a635-a2f481957a17' and final_score is null;  -- 2026-12-01 Girls Basketball vs Spring Lake Park
update public.club_events set final_score = array[36, 25] where id = '42597e11-b86b-4814-b566-26285fd6e63a' and final_score is null;  -- 2026-12-03 Sartell Wrestling vs Bemidji
update public.club_events set final_score = array[11, 59] where id = '33f39739-e35b-47d2-ba51-3c7ae562e8a3' and final_score is null;  -- 2026-12-03 Detroit Lakes Wrestling vs Sartell
update public.club_events set final_score = array[0, 5] where id = '230fbb20-ab43-4ed2-a1c6-4f3706346d99' and final_score is null;  -- 2026-12-03 Fergus Falls Boys Hockey vs St. Cloud

-- GM-07: the quad is a meet, not a team, so its About no longer names it as one (Milaca, Zimmerman and Isle list the
-- same quad). River Lakes hosts the Dec 22 game: its title as the fixed read_events.game_title now gives it.
update public.club_events set description = 'Varsity wrestling: Sauk Rapids-Rice hosts a four-team meet.'
where id = '693df12c-6a25-43d6-9813-3524492d950c' and description = 'Varsity wrestling: Sauk Rapids-Rice hosts Sauk Rapids-Rice Wrestling Quad.';
update public.club_events set title = 'River Lakes Girls Hockey vs Buffalo',
  description = 'Varsity girls hockey: River Lakes hosts Buffalo-Annandale-Maple Lake.'
where id = 'bdfe6ed1-7d77-4a64-b0d9-3c1e662690bd' and title = 'Girls Hockey vs Buffalo';
