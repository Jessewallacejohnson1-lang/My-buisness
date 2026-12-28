-- A #tag typed only in a comment opened a white page (BP app break-it 53; Jesse's yes 2026-12-27, "Yes to all", pick
-- 5: the page "also shows the post that has the comment"). `get_tag_posts` matched a post's own words alone, so a
-- tag tapped in a comment had no post to show. Now a post also matches when a shown comment on it carries the tag,
-- by the same tag rule, and only a comment the caller may read (not waiting, not declined, not by someone blocked
-- either way). Who sees the post itself is unchanged, Friends posts too; each post once, newest first.
-- Same name, arguments, columns, order and grants. No table, column or row changes.
-- From 20261225172301_comment_counts.sql's copy; only the tag line in `where` differs.
--
-- Roll back: re-run 20261225172301_comment_counts.sql's get_tag_posts.

create or replace function public.get_tag_posts(p_tag text)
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
                                                           'poll', private.post_poll(e.id),
                                                           -- Its comments as its sheet lists them, as the Town feed's.
                                                           'comments', private.comment_count(e.id)))
  from public.club_events e
  cross join lateral (select private.post_poster(e.submitted_by, e.tagged, e.as_place, e.as_page) as poster) pp
  where p_tag ~ '^[[:alnum:]_]{1,100}$'
    and e.kind = 'post' and e.status = 'approved'
    and e.created_at <= now()
    -- In the post's own words, or in a comment on it that its sheet lists: shown, and by the read rule on
    -- event_comments (this runs as the caller) never one by someone either of you blocked.
    and (e.title ~* ('(^|\s)#' || p_tag || '($|[^[:alnum:]_])')
         or exists (select 1 from public.event_comments c
                    where c.event_id = e.id and c.status = 'shown'
                      and c.body ~* ('(^|\s)#' || p_tag || '($|[^[:alnum:]_])')))
    and private.shows_poster(e.submitted_by)
    and not exists (select 1 from public.feed_mutes m where m.user_id = auth.uid()
                    and m.host = coalesce(e.as_place, e.as_page::text, e.submitted_by::text))
    and not exists (select 1 from private.my_not_interested() n where n.item_id = e.id)
    and pp.poster is not null
  order by e.created_at desc, e.id
  limit 200
$$;
