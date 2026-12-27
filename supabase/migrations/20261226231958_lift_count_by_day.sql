-- The graph page counts a lift on the day it happened (BP app docs/plans/feed-learns, ticket 31; Jesse's yes, 2026-12-26).
--
--   private.graph_guesses    20261203042856_graph_town_kept.sql's judged a week's cards by the taps before its Monday, so an
--                            account made that week showed 0 lifted cards whatever its Feed did (1 since Dec 7, against 18
--                            of 56 on Dec 25 and 26 counted by day). Now each card by the taps before the Town day it was
--                            first seen that week. The Feed itself is unchanged.
--   private.graph_town       the weeks of Nov 23, Nov 30 and Dec 21 are worked out again. The weeks of Dec 7 and 14 keep
--                            their old totals: the accounts behind them are gone.
--
-- Roll back: that migration's definition. The old kept totals (lifted and touched, others and touched): Nov 23
-- 116 and 17, 243 and 15; Nov 30 145 and 14, 289 and 19; Dec 21 (to Dec 26) 0, 103 and 19.

-- Each person's cards new to them in [p_from, p_to): seen in the Feed then, not touched before the Town day they were
-- first seen in it. Their guess at that day's start (best key), as the Feed knew it, and whether they touched it by p_to.
-- With p_user, that person's alone.
create or replace function private.graph_guesses(p_from timestamptz, p_to timestamptz, p_user uuid default null)
returns table (user_id uuid, item_id uuid, kind text, key text, guess float8, lifted boolean, touched boolean)
language sql
stable
set search_path = ''
as $$
  with views as (
    select a.user_id, a.item_id, a.at from public.feed_actions a
    where a.action = 'view' and a.at >= p_from and a.at < p_to and (p_user is null or a.user_id = p_user)
    union all
    select v.user_id, v.item_id, v.at from public.news_views v
    where v.at >= p_from and v.at < p_to and (p_user is null or v.user_id = p_user)
  ),
  seen as (
    select v.user_id, v.item_id, (min(v.at) at time zone 'America/Chicago')::date as day from views v group by 1, 2
  ),
  days as (
    select s.user_id, greatest(p_from, s.day::timestamp at time zone 'America/Chicago') as starts,
           array_agg(s.item_id) as ids
    from seen s
    group by s.user_id, s.day
  )
  select g.*
  from days d
  cross join lateral (
    with best as (
      select distinct on (k.item_id) k.*
      from private.key_chances(d.starts, d.user_id, d.ids) k
      order by k.item_id, k.up - k.down desc, k.kind, k.key
    )
    select d.user_id, m.item_id, b.kind, b.key,
           -- A card with no key (routine business, importance 1) has no guess.
           case when b.item_id is not null then least(1, greatest(0, b.chance) / 0.3) end as guess,
           coalesce(b.up, 0) > 0 as lifted,
           coalesce(o_end.touched, false) as touched
    from unnest(d.ids) as m(item_id)
    left join best b on b.item_id = m.item_id
    left join private.card_outcomes(d.starts, d.user_id) o_start on o_start.item_id = m.item_id
    left join private.card_outcomes(p_to, d.user_id) o_end on o_end.item_id = m.item_id
    where not coalesce(o_start.touched, false)
  ) g
$$;

select private.keep_graph_week(d) from unnest(array['2026-11-23', '2026-11-30', '2026-12-21']::date[]) d;
