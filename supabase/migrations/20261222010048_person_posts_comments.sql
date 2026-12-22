-- A person's posts on their Profile carry their comment count, as the Town feed's and a tag's do (BP app backlog 71,
-- found at the run's review): `get_person_posts` copied `get_post`'s row, which has none, so a post with comments showed
-- a bare bubble there. Only the poster jsonb gains 'comments'; the rule on who sees what is unchanged. Adds only.
--
-- Roll back: re-run 20261221201539_person_posts.sql's create as create or replace.

create or replace function public.get_person_posts(p_user uuid)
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
                                                           'at_names', private.post_at_names(e.at_names),
                                                           -- Its comments as its sheet lists them, as get_tag_posts.
                                                           'comments', private.comment_count(e.id)))
  from public.club_events e
  cross join lateral (select private.post_poster(e.submitted_by, e.tagged, e.as_place, e.as_page) as poster) pp
  where e.submitted_by = p_user
    and e.as_place is null and e.as_page is null
    and e.kind = 'post' and e.status = 'approved'
    and e.created_at <= now()
    and private.shows_poster(e.submitted_by)
    and not exists (select 1 from public.feed_mutes m where m.user_id = auth.uid()
                    and m.host = e.submitted_by::text)
    and not exists (select 1 from private.my_not_interested() n where n.item_id = e.id)
    and pp.poster is not null
  order by e.created_at desc, e.id
  limit 200
$$;
revoke execute on function public.get_person_posts(uuid) from public;
grant execute on function public.get_person_posts(uuid) to anon, authenticated;
