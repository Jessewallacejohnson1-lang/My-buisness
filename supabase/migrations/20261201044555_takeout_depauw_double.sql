-- Take-out, 2026-11-30 (found on game-card 38's proof): two copies of one thing. Jesse's standing yes (MEMORY.md,
-- 2026-11-03): a doubled Event comes out without asking.

update public.club_events set status = 'rejected', review_reason = 'other' where id in (
  '5642c818-db31-44d4-b36c-419a9b0a60a1'  -- "Football vs. DePauw: NCAA playoffs", Dec 5 12 PM, SJU Athletic Activities: the same calendar's second listing of the game, with no teams, so it drew a plain card beside the game card. Kept c5664415 "SJU Football vs DePauw: NCAA Third Round" (fuller About).
);
