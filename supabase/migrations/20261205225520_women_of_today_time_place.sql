-- St. Joseph Women of Today meet at 6 PM at Millstream Park (BP app data-audit 05, GM-08; Jesse's yes 2026-12-05).
-- Proof: the chapter's own Facebook post of 2026-11-04 ("monthly meeting November 9, at 6 o'clock at Millstream Park in
-- Saint Joseph"); mnwt.org's chapter list also gives 6:00 pm. The old 6:30 and Fire Hall came from a Newsleaders story
-- of 2024-02-02.
-- Way back: meets time '18:30', schedule '2nd Mondays at 6:30 PM', location 'St. Joseph Fire Station', place_entry_id
-- null, description '... at the St. Joseph Fire Hall, ...'.
update public.clubs set
  meets = '[{"days": ["mon"], "time": "18:00", "weeks": [2], "what": "Meeting"}]'::jsonb,
  schedule = '2nd Mondays at 6 PM',
  location = 'Millstream Park',
  place_entry_id = 'millstream-park',
  description = replace(description, 'at the St. Joseph Fire Hall', 'at Millstream Park')
where id = 'f7ef66bb-0082-4203-b426-4f49241b0981' and schedule = '2nd Mondays at 6:30 PM';
