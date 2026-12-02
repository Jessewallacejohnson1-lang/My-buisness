-- Test installs stay out of the Town (BP app docs/plans/feed-learns, ticket 12; Jesse's yes, 2026-12-01). A screenshot
-- run, a bp-build proof account and any account made on a simulator carry `"test": true` in their user_metadata, set by
-- the install at sign-up (AuthStore). The Town's rates and the morning importance signals leave those accounts out, as
-- the signals already leave the admin out. A person can write their own user_metadata, so the mark is theirs to set:
-- it only ever takes their own taps out of the Town. Older test accounts carry no mark; their taps age out by Jan 14.
--
--   private.town_key_rates   20261127062114_feed_learns_from_taps.sql's, with marked accounts left out of `u`. Remade,
--                            as a materialized view's query can't change in place; its cron job refreshes it by name.
--   importance_signals(ids)  20261129174018_importance_moves.sql's, with marked accounts left out beside the admin's.
--
-- Roll back: those two migrations' definitions of each, with the same index and grants.

drop materialized view private.town_key_rates;
-- kind '' and key '': the Town's overall rate, per card seen.
create materialized view private.town_key_rates as
  with u as (
    -- Everyone with a tap, each read the way their own Feed reads them; a test install isn't the Town.
    select f.user_id from public.feed_actions f union select r.user_id from public.event_rsvps r
    union select l.user_id from public.event_likes l union select s.user_id from public.event_saves s
    union select c.user_id from public.event_comments c union select n.user_id from public.news_actions n
    union select v.user_id from public.news_views v union select h.user_id from public.news_likes h
    except select a.id from auth.users a where a.raw_user_meta_data -> 'test' = 'true'::jsonb
  ),
  o as (
    select o.* from u cross join lateral private.card_outcomes(now(), u.user_id) o
  )
  select k.kind, k.key, count(*)::int as cards, sum(o.outcome)::float8 as worth
  from o
  join private.card_keys k on k.item_id = o.item_id
  group by 1, 2
  union all
  select '', '', count(*)::int, coalesce(sum(o.outcome), 0)::float8 from o;
create unique index town_key_rates_key_idx on private.town_key_rates (kind, key);
revoke all on private.town_key_rates from public, anon, authenticated;

create or replace function public.importance_signals(p_ids uuid[])
returns table (id uuid, going int, hearts int, comments int, places int, seen int, tapped int)
language sql
stable
security definer
set search_path = ''
as $$
  -- Jesse trying the app and a test install are not the Town.
  with left_out as (
    select u.id from auth.users u
    where coalesce(u.raw_app_meta_data -> 'admin' = 'true'::jsonb, false)
       or coalesce(u.raw_user_meta_data -> 'test' = 'true'::jsonb, false)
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
      and a.user_id not in (select id from left_out)
    group by 1
  )
  select i.id,
         (select count(*) from public.event_rsvps r where r.event_id = i.id and r.user_id not in (select id from left_out))::int as going,
         ((select count(*) from public.event_likes l where l.event_id = i.id and l.user_id not in (select id from left_out))
          + (select count(*) from public.news_likes l where l.item_id = i.id and l.user_id not in (select id from left_out)))::int as hearts,
         (select count(*) from public.event_comments c where c.event_id = i.id and c.user_id not in (select id from left_out))::int as comments,
         (select count(distinct m.source_name) from public.event_mentions m where m.event_id = i.id)::int as places,
         coalesce(t.seen, 0) as seen, coalesce(t.tapped, 0) as tapped
  from unnest(p_ids) i(id)
  left join taps t on t.item_id = i.id;
$$;
revoke all on function public.importance_signals(uuid[]) from public, anon, authenticated;
grant execute on function public.importance_signals(uuid[]) to watch, service_role;
