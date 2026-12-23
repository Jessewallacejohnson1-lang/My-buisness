-- Polls: only real accounts vote (BP app backlog 95, the review). A guest session takes the authenticated role, so
-- without this a fresh guest could vote again and again. The same restrictive rule the anonymous accounts migration
-- puts on publishing (20261009220000_anonymous_accounts.sql); guests still see the choices.
--
--   public.poll_votes   adds: the restrictive rule "real accounts vote".
--
-- Rollback: drop policy "real accounts vote" on public.poll_votes;

create policy "real accounts vote" on public.poll_votes as restrictive for insert to authenticated
  with check ((select public.is_real_account()));
