-- Each neighbour counts once in the Town's rates (BP app docs/plans/feed-learns, ticket 16; Jesse's yes, 2026-12-02 and
-- 2026-12-03). A key's Town rate counted every card each person tapped, so the one who tapped the most outvoted everyone:
-- one account Going to a host's 120 cards moved its rate from 0.048 to 0.377.
--
--   private.town_key_rates   20261203035605_neighbours_count.sql's people, each now counted once: a person's own average on
--                            the key, weighted by their cards on it up to 5 (one card says little; 5 is where the Feed
--                            trusts a person's own taps), then averaged over people. `rate` is null until 10 different
--                            neighbours and 20 cards stand behind a key, and the overall rate (kind '', key '') until 10
--                            neighbours; a reader then takes the overall rate, else 0. `cards` and `people` stay for the
--                            graph page and the probes. Remade, as a materialized view's query can't change in place; its
--                            cron job refreshes it by name.
--   private.key_chances      20261203042856_graph_town_kept.sql's, reading `rate`.
--   public.feed_graph(week)  20261203042856_graph_town_kept.sql's, reading `rate`; each key says `few` when its Town line is
--                            the overall rate, for too few people.
--
-- Roll back: 20261203035605_neighbours_count.sql's town_key_rates (with its index and grants), then
-- 20261203042856_graph_town_kept.sql's key_chances and feed_graph.

drop materialized view private.town_key_rates;
create materialized view private.town_key_rates as
  with u as (
    -- Every neighbour with a tap, each read the way their own Feed reads them; admin and test installs aren't the Town.
    (select f.user_id from public.feed_actions f union select r.user_id from public.event_rsvps r
     union select l.user_id from public.event_likes l union select s.user_id from public.event_saves s
     union select c.user_id from public.event_comments c union select n.user_id from public.news_actions n
     union select v.user_id from public.news_views v union select h.user_id from public.news_likes h)
    intersect select n.id from private.neighbours n where not n.admin
  ),
  o as (
    select u.user_id, o.* from u cross join lateral private.card_outcomes(now(), u.user_id) o
  ),
  -- Each person once per key: their cards on it and their average.
  per_key as (
    select o.user_id, k.kind, k.key, count(*) as cards, avg(o.outcome) as rate
    from o
    join private.card_keys k on k.item_id = o.item_id
    group by 1, 2, 3
  ),
  per_person as (
    select o.user_id, count(*) as cards, avg(o.outcome) as rate from o group by 1
  )
  select p.kind, p.key, sum(p.cards)::int as cards, count(*)::int as people,
         case when count(*) >= 10 and sum(p.cards) >= 20
              then sum(least(p.cards, 5) * p.rate) / sum(least(p.cards, 5)) end::float8 as rate
  from per_key p
  group by 1, 2
  union all
  select '', '', coalesce(sum(p.cards), 0)::int, count(*)::int,
         case when count(*) >= 10 then sum(least(p.cards, 5) * p.rate) / sum(least(p.cards, 5)) end::float8
  from per_person p;
create unique index town_key_rates_key_idx on private.town_key_rates (kind, key);
revoke all on private.town_key_rates from public, anon, authenticated;

create or replace function private.key_chances(p_now timestamptz, p_user uuid, p_ids uuid[])
returns table (item_id uuid, kind text, key text, town float8, chance float8, up float8, down float8)
language sql
stable
set search_path = ''
as $$
  with mine as materialized (
    select o.item_id, o.outcome, o.touched from private.card_outcomes(p_now, p_user) o
  ),
  my_keys as materialized (
    select k.kind, k.key, count(*) filter (where m.touched) as touched, count(*) filter (where not m.touched) as passed,
           sum(m.outcome) as worth
    from mine m
    join private.card_keys k on k.item_id = m.item_id
    -- Asked by id, card_keys works out only these cards; joined alone it worked out every card (56 ms a call).
    where k.item_id = any(array(select x.item_id from mine x))
    group by 1, 2
  ),
  overall as (
    select r.rate from private.town_key_rates r where r.kind = ''
  ),
  -- Each asked card's keys, with the person's taps on other cards that carry them.
  asked as (
    select k.item_id, k.kind, k.key,
           coalesce(r.rate, (select o.rate from overall o), 0) as town,
           coalesce(mk.touched, 0) - case when s.touched then 1 else 0 end as touched,
           coalesce(mk.passed, 0) - case when not s.touched then 1 else 0 end as passed,
           coalesce(mk.worth, 0) - coalesce(s.outcome, 0) as worth
    from private.card_keys k
    left join my_keys mk on mk.kind = k.kind and mk.key = k.key
    left join mine s on s.item_id = k.item_id
    left join private.town_key_rates r on r.kind = k.kind and r.key = k.key
    where k.item_id = any(p_ids)
  ),
  chance as (
    select a.item_id, a.kind, a.key, a.town,
           a.town + case when a.touched + a.passed > 0
                         then least(1, (a.touched + 0.1 * a.passed) / 5.0) * (a.worth / (a.touched + a.passed) - a.town)
                         else 0 end as chance
    from asked a
  )
  select c.item_id, c.kind, c.key, c.town, c.chance,
         greatest(0, least(1, (c.chance - c.town) / greatest(0.3 - c.town, 0.1))),
         greatest(0, least(1, (c.town - c.chance) / greatest(c.town + 0.1, 0.01)))
  from chance c
$$;
revoke execute on function private.key_chances(timestamptz, uuid, uuid[]) from public, anon, authenticated;

create or replace function public.feed_graph(p_week date default null)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with week as (
    select d as day,
           d::timestamp at time zone 'America/Chicago' as starts,
           least(now(), (d + 7)::timestamp at time zone 'America/Chicago') as ends
    from (select date_trunc('week', coalesce(p_week, (now() at time zone 'America/Chicago')::date))::date as d) w
  ),
  overall as (
    select r.rate from private.town_key_rates r where r.kind = ''
  ),
  my_keys as (
    select k.kind, k.key, count(*) as cards, count(*) filter (where o.touched) as touched,
           count(*) filter (where not o.touched) as passed, sum(o.outcome) as worth
    from week, private.card_outcomes(week.ends, auth.uid()) o
    join private.card_keys k on k.item_id = o.item_id
    group by 1, 2
  ),
  keys as (
    select m.*, coalesce(r.rate, (select o.rate from overall o), 0) as town, r.rate is null as few
    from my_keys m
    left join private.town_key_rates r on r.kind = m.kind and r.key = m.key
  ),
  key_rows as (
    select k.kind, k.key, k.cards, k.touched, k.few,
           least(1, greatest(0, k.town) / 0.3) as town,
           -- The Feed's own blend (key_chances), with every card he met.
           least(1, greatest(0, k.town + least(1, (k.touched + 0.1 * k.passed) / 5.0)
                                         * (k.worth / (k.touched + k.passed) - k.town)) / 0.3) as chance
    from keys k
  ),
  named as (
    select r.*,
           case r.kind
             when 'host' then coalesce((select c.name from public.clubs c where c.id::text = r.key),
                                       (select p.display_name from public.town_profiles p where p.user_id::text = r.key),
                                       r.key)
             when 'team' then coalesce((select t.short_name from public.teams t where t.id = split_part(r.key, '|', 1)),
                                       split_part(r.key, '|', 1)) || ' ' || split_part(r.key, '|', 2)
             when 'place' then coalesce((select pl.name from public.places pl where pl.entry_id = r.key order by pl.name limit 1), r.key)
             else r.key
           end as name
    from key_rows r
  ),
  my_cards as (
    select g.item_id, coalesce(e.title, b.title) as title, case when e.id is null then 'news' else coalesce(e.kind, 'event') end as card,
           g.kind, g.key, round(g.guess::numeric, 3) as guess, g.lifted, g.touched
    from week, private.graph_guesses(week.starts, week.ends, auth.uid()) g
    left join public.club_events e on e.id = g.item_id
    left join public.board_items b on b.id = g.item_id
  ),
  -- The Town from the kept totals (private.graph_town, kept each night).
  bands as (
    select t.band, sum(t.cards)::int as cards, sum(t.touched)::int as touched
    from week, private.graph_town t where t.week = week.day and t.band is not null group by 1
  ),
  weeks as (
    select w.day, coalesce(sum(t.cards) filter (where t.lifted), 0)::int as lifted,
           coalesce(sum(t.touched) filter (where t.lifted), 0)::int as lifted_touched,
           coalesce(sum(t.cards) filter (where not t.lifted), 0)::int as other,
           coalesce(sum(t.touched) filter (where not t.lifted), 0)::int as other_touched
    from week,
         lateral (select (week.day - 7 * i)::date as day from generate_series(0, 7) i) w
         left join private.graph_town t on t.week = w.day
    group by 1
  )
  select jsonb_build_object(
    'week_start', week.day,
    'me', jsonb_build_object(
      'keys', coalesce((select jsonb_agg(jsonb_build_object('kind', n.kind, 'name', n.name, 'cards', n.cards,
                                                            'touched', n.touched, 'town', round(n.town::numeric, 3),
                                                            'few', n.few,
                                                            'chance', round(n.chance::numeric, 3))
                                         order by n.chance desc, n.cards desc, n.name) from named n), '[]'::jsonb),
      'cards', coalesce((select jsonb_agg(to_jsonb(c) - 'item_id' || jsonb_build_object('id', c.item_id)
                                          order by c.guess desc, c.title) from my_cards c), '[]'::jsonb)),
    'town', jsonb_build_object(
      'bands', coalesce((select jsonb_agg(to_jsonb(b) order by b.band) from bands b), '[]'::jsonb),
      'weeks', coalesce((select jsonb_agg(to_jsonb(w) order by w.day) from weeks w), '[]'::jsonb)))
  from week
  where public.is_admin()
$$;
