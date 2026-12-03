-- The graph page in under a second at any size (BP app docs/plans/feed-learns, ticket 20; Jesse's yes, 2026-12-02).
-- At 1,000 people public.feed_graph took over 5 minutes: it worked out every person's guesses for each of 8 weeks on
-- every read. Two changes:
--
--   private.key_chances  asks card_keys only for the person's own cards. Joined alone, card_keys worked out the keys
--                        of every card (56 ms a call, at the cards of 2026-12-01); now about 7 ms. my_learned calls it
--                        on every Feed open, so the Feed gains the same. The numbers it gives are the same.
--   private.graph_town   each week's Town totals (cards and touched, by 10% band and lifted or not), kept each night by
--                        private.keep_graph_week for the week of yesterday, so Monday's run closes the week before.
--                        Totals only: no person's rows are kept. The page's Town lines read it, so this week shows up
--                        to the last night (Jesse, 2026-12-02); the admin's own keys and cards stay live.
--
-- Roll back: select cron.unschedule('graph-town'); drop function private.keep_graph_week(date); drop table
-- private.graph_town; then key_chances, graph_guesses and feed_graph as 20261130175128_feed_graph.sql makes them (drop
-- function private.graph_guesses(timestamptz, timestamptz, uuid) first).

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
    select r.worth / nullif(r.cards, 0) as rate from private.town_key_rates r where r.kind = ''
  ),
  -- Each asked card's keys, with the person's taps on other cards that carry them.
  asked as (
    select k.item_id, k.kind, k.key,
           coalesce(case when r.cards >= 20 then r.worth / r.cards end, (select o.rate from overall o), 0) as town,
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

drop function private.graph_guesses(timestamptz, timestamptz);
-- Each person's cards new to them in [p_from, p_to): first seen in the Feed then, not touched before p_from. Their guess
-- at p_from (best key), and whether they touched it by p_to. With p_user, that person's alone.
create function private.graph_guesses(p_from timestamptz, p_to timestamptz, p_user uuid default null)
returns table (user_id uuid, item_id uuid, kind text, key text, guess float8, lifted boolean, touched boolean)
language sql
stable
set search_path = ''
as $$
  with seen as (
    select a.user_id, a.item_id from public.feed_actions a
    where a.action = 'view' and a.at >= p_from and a.at < p_to and (p_user is null or a.user_id = p_user)
    union
    select v.user_id, v.item_id from public.news_views v where v.at >= p_from and v.at < p_to and (p_user is null or v.user_id = p_user)
  ),
  people as (select distinct s.user_id from seen s)
  select g.*
  from people p
  cross join lateral (
    with mine as (select s.item_id from seen s where s.user_id = p.user_id),
    best as (
      select distinct on (k.item_id) k.*
      from private.key_chances(p_from, p.user_id, array(select m.item_id from mine m)) k
      order by k.item_id, k.up - k.down desc, k.kind, k.key
    )
    select p.user_id, m.item_id, b.kind, b.key,
           -- A card with no key (routine business, importance 1) has no guess.
           case when b.item_id is not null then least(1, greatest(0, b.chance) / 0.3) end as guess,
           coalesce(b.up, 0) > 0 as lifted,
           coalesce(o_end.touched, false) as touched
    from mine m
    left join best b on b.item_id = m.item_id
    left join private.card_outcomes(p_from, p.user_id) o_start on o_start.item_id = m.item_id
    left join private.card_outcomes(p_to, p.user_id) o_end on o_end.item_id = m.item_id
    where not coalesce(o_start.touched, false)
  ) g
$$;
revoke execute on function private.graph_guesses(timestamptz, timestamptz, uuid) from public, anon, authenticated;

create table private.graph_town (
  week date not null,     -- the week's Monday, Town time
  band int,               -- the guess in 10% bands, 0 to 9; null: a card with no key, so no guess
  lifted boolean not null,
  cards int not null,
  touched int not null,
  kept_at timestamptz not null default now()
);
create index graph_town_week on private.graph_town (week);
revoke all on private.graph_town from public, anon, authenticated;

-- The week holding p_day, worked out again whole: idempotent, so the night after a week ends closes it.
create function private.keep_graph_week(p_day date)
returns void
language sql
set search_path = ''
as $$
  delete from private.graph_town where week = date_trunc('week', p_day)::date;
  insert into private.graph_town (week, band, lifted, cards, touched)
  select w.d, least(9, floor(g.guess * 10))::int, g.lifted, count(*), count(*) filter (where g.touched)
  from (select date_trunc('week', p_day)::date as d) w,
       private.graph_guesses(w.d::timestamp at time zone 'America/Chicago',
                             least(now(), (w.d + 7)::timestamp at time zone 'America/Chicago')) g
  group by 1, 2, 3;
$$;
revoke execute on function private.keep_graph_week(date) from public, anon, authenticated;

-- 4 AM Town time (10:00 UTC; 5 AM in summer): the week of yesterday.
select cron.schedule('graph-town', '0 10 * * *',
  $$select private.keep_graph_week(((now() at time zone 'America/Chicago') - interval '1 day')::date)$$);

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
    select r.worth / nullif(r.cards, 0) as rate from private.town_key_rates r where r.kind = ''
  ),
  my_keys as (
    select k.kind, k.key, count(*) as cards, count(*) filter (where o.touched) as touched,
           count(*) filter (where not o.touched) as passed, sum(o.outcome) as worth
    from week, private.card_outcomes(week.ends, auth.uid()) o
    join private.card_keys k on k.item_id = o.item_id
    group by 1, 2
  ),
  keys as (
    select m.*, coalesce(case when r.cards >= 20 then r.worth / r.cards end, (select o.rate from overall o), 0) as town
    from my_keys m
    left join private.town_key_rates r on r.kind = m.kind and r.key = m.key
  ),
  key_rows as (
    select k.kind, k.key, k.cards, k.touched,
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

-- The 8 weeks the page shows, this one included.
select private.keep_graph_week((now() at time zone 'America/Chicago')::date - 7 * i) from generate_series(0, 7) i;
