-- The bell names the Place or Organizer page a post was posted as (BP app docs/plans/business-accounts, ticket 16; Jesse's
-- yes at Check-in 1, 2026-12-12): a mention, tag or comment row on a post as a Place or page shows that Place's or page's
-- name and logo, not the person who runs it, and a mute on the Place or page keeps its rows out of the bell, as in the
-- Town feed. Comments on a post as a Place or page reach whoever runs it now ('commented'), not the person who posted it.
--
-- Both functions are 20261121051250_comments_work.sql's, changed only in the lines that read the poster, the mute and
-- whose post it is. Roll back: re-run those two from that file.

create or replace function public.get_my_comment_notices()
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
  poster jsonb,
  how text,
  who jsonb,
  others int,
  at timestamptz
)
language sql
stable
security invoker
set search_path = ''
as $$
  with mine as (
    select c.event_id, case when case when e.as_place is null and e.as_page is null then e.submitted_by = auth.uid()
                       else private.runs_as(auth.uid(), e.as_place, e.as_page) end then 'commented' else 'replied' end as how,
           c.user_id, c.created_at
    from public.event_comments c
    join public.club_events e on e.id = c.event_id
    where c.status = 'shown' and c.user_id <> auth.uid() and c.created_at > now() - interval '7 days'
      and (case when e.as_place is null and e.as_page is null then e.submitted_by = auth.uid()
                else private.runs_as(auth.uid(), e.as_place, e.as_page) end
           or coalesce(c.at_names, '[]'::jsonb) @> jsonb_build_array(jsonb_build_object('kind', 'user', 'id', auth.uid())))
      and not exists (select 1 from public.feed_mutes m
                      where m.user_id = auth.uid() and m.host in (c.user_id::text, coalesce(e.as_place, e.as_page::text, e.submitted_by::text)))
      and not exists (select 1 from private.my_not_interested() n where n.item_id = e.id)
  ),
  rows as (
    select m.event_id, m.how, max(m.created_at) as at, count(distinct m.user_id)::int - 1 as others,
           (array_agg(m.user_id order by m.created_at desc))[1] as newest
    from mine m
    group by 1, 2
  )
  select e.id, e.title, e.location, e.image_url, e.created_at, e.created_at + interval '7 days',
         private.heart_count(e.id),
         exists (select 1 from public.event_likes h where h.event_id = e.id and h.user_id = auth.uid()),
         'post'::text,
         pp.poster || jsonb_strip_nulls(jsonb_build_object('aspect', e.image_aspect, 'more_photos', e.more_photos,
                                                           'friends_only', e.friends_only,
                                                           'at_names', private.post_at_names(e.at_names),
                                                           'comments', private.comment_count(e.id))),
         r.how,
         private.post_poster(r.newest, null) - 'tagged',
         r.others,
         r.at
  from rows r
  join public.club_events e on e.id = r.event_id
  cross join lateral (select private.post_poster(e.submitted_by, e.tagged, e.as_place, e.as_page) as poster) pp
  where pp.poster is not null
  order by r.at desc
  limit 30
$$;
revoke execute on function public.get_my_comment_notices() from public, anon;
grant execute on function public.get_my_comment_notices() to authenticated;

create or replace function public.get_my_mentions()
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
  poster jsonb,
  how text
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
                                                           'comments', private.comment_count(e.id))),
         case when coalesce(e.at_names, '[]'::jsonb) @> jsonb_build_array(jsonb_build_object('kind', 'user', 'id', auth.uid()))
              then 'named' else 'tagged' end
  from public.club_events e
  cross join lateral (select private.post_poster(e.submitted_by, e.tagged, e.as_place, e.as_page) as poster) pp
  where e.kind = 'post' and e.status = 'approved'
    and e.created_at > now() - interval '7 days'
    and e.submitted_by <> auth.uid()
    and (auth.uid() = any (e.tagged)
         or coalesce(e.at_names, '[]'::jsonb) @> jsonb_build_array(jsonb_build_object('kind', 'user', 'id', auth.uid())))
    and private.shows_poster(e.submitted_by)
    and not exists (select 1 from public.feed_mutes m where m.user_id = auth.uid() and m.host = coalesce(e.as_place, e.as_page::text, e.submitted_by::text))
    and not exists (select 1 from private.my_not_interested() n where n.item_id = e.id)
    and pp.poster is not null
  order by e.created_at desc
  limit 30
$$;
revoke execute on function public.get_my_mentions() from public, anon;
grant execute on function public.get_my_mentions() to authenticated;
