-- The tax levy story above the Perkins one in the Town feed (Jesse's yes, 2026-12-26). Both are the Newsleaders', and the
-- feed counts a source's second News half; with their levels even, the newer one led. Perkins goes a minute before the tax story.
-- Guard: only while Perkins is the newer of the two.
update public.board_items p
set published_at = t.published_at - interval '1 minute'
from public.board_items t
where p.id = 'b8a6d1a8-736b-4734-8806-988d033be978'
  and t.id = '418b310a-fddf-4513-a7d8-7bffa06eb692'
  and p.published_at >= t.published_at;
