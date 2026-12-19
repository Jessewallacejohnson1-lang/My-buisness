-- One post by its id (BP app backlog 20; Jesse's yes 2026-12-18): the bell's "You posted." row and pill open your post
-- even once it is past the Town feed's loaded cards. The row is `get_tag_posts`' (20261207174702_post_as_place.sql), a
-- post as the Town feed sends it, read with the feed's own decoder, and by the same rule on who sees what: approved,
-- never from a poster you blocked or who blocked you, muted or hidden by you; a Friends-only post only for the poster
-- and their friends (club_events' own read rule, security invoker). Adds only.
--
-- Roll back: drop function public.get_post(uuid);

create function public.get_post(p_id uuid)
returns table (
  id uuid,
  title text,
  location text,
  image_url text,
  created_at timestamptz,
  leaves_at timestamptz,
  heart_count int,
  hearted boolean,
  kind text,
  poster jsonb
)
language sql
stable
security invoker
set search_path = ''
as $$
  select e.id, e.title, e.location, e.image_url, e.created_at, e.created_at + interval '7 days',
         private.heart_count(e.id),
         exists (select 1 from public.event_likes h where h.event_id = e.id and h.user_id = auth.uid()),
         'post'::text,
         pp.poster || jsonb_strip_nulls(jsonb_build_object('aspect', e.image_aspect, 'more_photos', e.more_photos,
                                                           'friends_only', e.friends_only,
                                                           'at_names', private.post_at_names(e.at_names)))
  from public.club_events e
  cross join lateral (select private.post_poster(e.submitted_by, e.tagged, e.as_place, e.as_page) as poster) pp
  where e.id = p_id
    and e.kind = 'post' and e.status = 'approved'
    and e.created_at <= now()
    and private.shows_poster(e.submitted_by)
    and not exists (select 1 from public.feed_mutes m where m.user_id = auth.uid()
                    and m.host = coalesce(e.as_place, e.as_page::text, e.submitted_by::text))
    and not exists (select 1 from private.my_not_interested() n where n.item_id = e.id)
    and pp.poster is not null
$$;
revoke execute on function public.get_post(uuid) from public;
grant execute on function public.get_post(uuid) to anon, authenticated;
