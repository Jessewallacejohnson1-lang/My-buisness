-- A neighbour's emergency post goes on Community at once (BP app friends 38; Jesse's yes, 2026-12-31, by name to "the
-- emergency mark on a post" and to deploying moderate-post).
--
-- The instant check (moderate-post `submit`) also says whether a new everyday post is an emergency: a danger or a
-- missing person or child, now, in or near the Town. When it is and the post went live, the function calls
-- add_emergency_story, which writes its Community story (the mark is the row's `why`: 'emergency', or 'missing person')
-- only when friends 29's
-- rules on whose posts may go still hold: town-wide (never Friends-only, never a Group's), a person's own (never a
-- business page or place), an adult's (private.chat_minor: under 18 or no birthday is out), an author nobody blocked,
-- with no open report, not banned, anonymous or nameless, and a post nobody reported.
--
-- The read rule on a post's story row (private.post_on_community):
--   - A report takes it off Community at once, until someone looks. The Review queue's Keep deletes the reports
--     (resolve_reports), so the story comes back; Take down rejects the post, so it is gone everywhere. Its own poster
--     still reads it, so their Take out of Community still deletes it.
--   - An emergency leaves 2 days after it was posted, a missing person 7, for its poster too: a danger that is over is
--     no emergency (the check's own rule), and those are an Incident's windows (friends 36). An edit of its words takes
--     it off at once (moderate-post), so "Found safe" does too.
--
-- Adds only: no column or row goes. Rolls back: drop function public.add_emergency_story(uuid, boolean); alter policy
-- "read community stories" on public.community_stories using (true); drop function private.post_on_community(uuid, text).

create function private.post_on_community(p_post uuid, p_why text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.club_events e
    where e.id = p_post
      and case p_why when 'emergency' then e.created_at > now() - interval '2 days'
                     when 'missing person' then e.created_at > now() - interval '7 days' else true end
      and (e.submitted_by = auth.uid() or not exists (select 1 from public.reports r where r.event_id = e.id)))
$$;
revoke execute on function private.post_on_community(uuid, text) from public;
grant execute on function private.post_on_community(uuid, text) to anon, authenticated;

alter policy "read community stories" on public.community_stories
  using (post_id is null or private.post_on_community(post_id, why));

-- True when it wrote the story; false when a rule keeps the post out, or it is one already.
create function public.add_emergency_story(p_post uuid, p_missing boolean default false)
returns boolean
language sql
security definer
set search_path = ''
as $$
  with added as (
    insert into public.community_stories (post_id, why)
    select e.id, case when p_missing then 'missing person' else 'emergency' end
    from public.club_events e
    where e.id = p_post and e.kind = 'post' and e.status = 'approved' and not e.friends_only and e.club_id is null
      and e.as_place is null and e.as_page is null and not private.chat_minor(e.submitted_by)
      and not exists (select 1 from private.blocks b where b.blocked_id = e.submitted_by)
      and not exists (select 1 from private.person_reports r where r.person_id = e.submitted_by and r.resolved_at is null)
      and not exists (select 1 from public.reports r where r.event_id = e.id)
      and exists (select 1 from public.town_profiles p join auth.users u on u.id = p.user_id
                  where p.user_id = e.submitted_by and not coalesce(u.is_anonymous, false)
                    and (u.banned_until is null or u.banned_until < now())
                    and p.display_name ~ '[[:alpha:]]')
    on conflict do nothing
    returning 1
  )
  select exists (select 1 from added)
$$;
revoke execute on function public.add_emergency_story(uuid, boolean) from public, anon, authenticated;
grant execute on function public.add_emergency_story(uuid, boolean) to service_role;
