-- Take out of Community (BP app friends 24): a neighbour whose post an agent picked as a Community story takes it out
-- from their post's menu, which deletes that one row. Only the post's own poster, only a post's row; News stories and
-- every other row stay the server's alone. Jesse's yes, 2026-12-20: "a rule lets the poster take out their own post".
-- Roll back: drop policy "posters take their post out" on public.community_stories;
drop policy if exists "posters take their post out" on public.community_stories;
create policy "posters take their post out" on public.community_stories
  for delete to authenticated
  using (exists (select 1 from public.club_events e
                 where e.id = community_stories.post_id and e.submitted_by = (select auth.uid())));
