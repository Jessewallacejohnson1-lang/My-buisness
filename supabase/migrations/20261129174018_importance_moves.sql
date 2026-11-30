-- Importance moves each morning (BP app docs/plans/feed-learns, ticket 08; Jesse's yes to the plan, 2026-11-29). What the
-- Town acts on rises, what nobody acts on falls: the morning's two importance helpers rate a card again when its signals
-- changed since it was last rated, one step a day at most (sources/scripts/importance_moves.py).
--
--   importance_signals   on club_events and board_items: the signals the card had when its level was last looked at
--                        ({"going", "hearts", "comments", "places", "tapped", "quiet"}), so the next morning asks only about
--                        what changed. Null: never looked at, counted as all zero.
--   importance_signals(ids)  each card's signals now, for the Watch key: Going, Hearts and comments; how many places post it
--                        (event_mentions); and, from the Feed's taps of the last 60 days, how many people saw it and how many
--                        did more than see it (an open, a share, a photo swipe, a place or map tap, the found link; a News
--                        item's from news_views and news_actions). The
--                        admin's own taps and marks are left out: Jesse trying the app is not the Town.
--
-- Roll back: drop function public.importance_signals(uuid[]); alter table public.club_events drop column importance_signals;
-- alter table public.board_items drop column importance_signals;

alter table public.club_events add column importance_signals jsonb;
alter table public.board_items add column importance_signals jsonb;

create function public.importance_signals(p_ids uuid[])
returns table (id uuid, going int, hearts int, comments int, places int, seen int, tapped int)
language sql
stable
security definer
set search_path = ''
as $$
  with admins as (
    select u.id from auth.users u where coalesce(u.raw_app_meta_data -> 'admin' = 'true'::jsonb, false)
  ),
  -- An Event's taps are in feed_actions; a News item's views in news_views and its other taps in news_actions.
  taps as (
    select a.item_id, count(distinct a.user_id)::int as seen,
           count(distinct a.user_id) filter (where a.action <> 'view')::int as tapped
    from (select f.item_id, f.user_id, f.action, f.at from public.feed_actions f
          where f.action in ('view', 'open', 'share', 'photo', 'place', 'map', 'link')
          union all
          select v.item_id, v.user_id, 'view', v.at from public.news_views v
          union all
          select n.item_id, n.user_id, n.action, n.at from public.news_actions n) a
    where a.item_id = any(p_ids) and a.at > now() - interval '60 days'
      and a.user_id not in (select id from admins)
    group by 1
  )
  select i.id,
         (select count(*) from public.event_rsvps r where r.event_id = i.id and r.user_id not in (select id from admins))::int as going,
         ((select count(*) from public.event_likes l where l.event_id = i.id and l.user_id not in (select id from admins))
          + (select count(*) from public.news_likes l where l.item_id = i.id and l.user_id not in (select id from admins)))::int as hearts,
         (select count(*) from public.event_comments c where c.event_id = i.id and c.user_id not in (select id from admins))::int as comments,
         (select count(distinct m.source_name) from public.event_mentions m where m.event_id = i.id)::int as places,
         coalesce(t.seen, 0) as seen, coalesce(t.tapped, 0) as tapped
  from unnest(p_ids) i(id)
  left join taps t on t.item_id = i.id;
$$;
revoke all on function public.importance_signals(uuid[]) from public, anon, authenticated;
grant execute on function public.importance_signals(uuid[]) to watch, service_role;
