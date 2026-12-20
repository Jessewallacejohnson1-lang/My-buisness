-- 2026-12-20, by hand. One News taken out, a double.
-- 7ab8cfd0 "Spring gymnastics opens Feb 15" (Granite City Gymnastics, told Dec 17) repeats
-- f7150301 "Spring gymnastics signup Feb 15" (told Nov 30): same sign-up day, same session, Mar 8 to May 22.
-- Kept: f7150301, the first telling. The feed still shows it, to Dec 30 (30 days at most).
update public.board_items
   set status = 'archived'
 where id = '7ab8cfd0-00a5-457a-9040-c46173567299';
