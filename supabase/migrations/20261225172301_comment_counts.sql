-- The comment bubble's number on every read that shows a post or a News (BP app break-it 24 and 52): a #tag's page
-- (`get_tag_posts`), a post opened by its link and the Community tab's picked posts (`get_post`), and Liked's News
-- (`get_my_likes`) sent no comment count, which the app reads as 0, so a post with comments showed a bare bubble there.
-- Each poster jsonb gains 'comments', as the Town feed's, a Profile's posts' (20261222010048) and the Community
-- stories' (20261221072401) have. Adds only; the rule on who sees what is unchanged. `get_following_news` stays as it
-- is: the app no longer reads it.
--
-- Roll back: re-run 20261222165847_polls.sql's get_post and get_tag_posts and 20261130045411_one_news_card.sql's
-- get_my_likes.

create or replace function public.get_post(p_id uuid)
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
  where e.id = p_id
    and e.kind = 'post' and e.status = 'approved'
    and e.created_at <= now()
    and private.shows_poster(e.submitted_by)
    and not exists (select 1 from public.feed_mutes m where m.user_id = auth.uid()
                    and m.host = coalesce(e.as_place, e.as_page::text, e.submitted_by::text))
    and not exists (select 1 from private.my_not_interested() n where n.item_id = e.id)
    and pp.poster is not null
$$;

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
    and e.title ~* ('(^|\s)#' || p_tag || '($|[^[:alnum:]_])')
    and private.shows_poster(e.submitted_by)
    and not exists (select 1 from public.feed_mutes m where m.user_id = auth.uid()
                    and m.host = coalesce(e.as_place, e.as_page::text, e.submitted_by::text))
    and not exists (select 1 from private.my_not_interested() n where n.item_id = e.id)
    and pp.poster is not null
  order by e.created_at desc, e.id
  limit 200
$$;

create or replace function public.get_my_likes(p_from date, p_now timestamptz default now())
returns table (card jsonb, news jsonb)
language sql
stable
security invoker
set search_path = public
as $$
  with mine as (
    select e.id, e.title, e.event_date
    from public.event_likes l
    join public.club_events e on e.id = l.event_id
    where l.user_id = auth.uid()
      and e.status = 'approved'
      and e.kind = 'event'
      and (e.event_date >= p_from or e.end_at > p_now)
      and (e.submitted_by is not null or e.source_name is not null)
  ),
  -- A story stays while the Town feed keeps it (Jesse, 2026-11-06, inside-cards 05): the News card says until when.
  -- Not the caller's own: seen, hidden or muted takes a story out of the feed but leaves your heart in Liked, as an
  -- Event's.
  stories as (
    select n.id, n.published_at,
           jsonb_build_object(
             'id', n.id, 'title', n.title, 'image_url', n.image_url, 'source_name', n.source_name,
             'created_at', n.shows_at, 'leaves_at', n.leaves_at,
             'place_picture', n.place_picture, 'description', n.blurb,
             'kind', 'news'::text, 'source_url', n.source_url,
             -- Its comments as its sheet lists them, in get_community_stories' words: none sent at 0.
             'poster', nullif(coalesce(n.poster, '{}'::jsonb)
                              || jsonb_strip_nulls(jsonb_build_object('comments', nullif(private.comment_count(n.id), 0))),
                              '{}'::jsonb),
             'heart_count', n.heart_count, 'hearted', n.hearted) as news
    from private.news_cards(array(select l.item_id from public.news_likes l where l.user_id = auth.uid()), p_now) n
  )
  select r.card, r.news
  from (
    -- The Event card, asked once for all of the rows.
    select ec.card, null::jsonb as news, 0 as part, m.event_date, m.title, null::timestamptz as published_at, m.id
    from mine m
    join private.event_cards(array(select x.id from mine x)) ec on ec.id = m.id
    union all
    select null, s.news, 1, null, null, s.published_at, s.id
    from stories s
  ) r
  order by r.part, r.event_date, r.title, r.published_at desc, r.id
$$;
