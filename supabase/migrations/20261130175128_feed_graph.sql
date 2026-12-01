-- The graph page (BP app docs/plans/feed-learns, ticket 07; Jesse's yes, 2026-11-30): whether the Feed's learned guesses
-- come true. One admin-only read, `public.feed_graph(week)`, as one JSON object:
--
--   me.keys    the admin's own keys (tag, Interest, host or team, place) met in the last 60 days, each with the Town's
--              rate and his own chance, the way his Feed reads them at the week's end;
--   me.cards   each card new to him that he saw that week, its guess at the week's start (its best key, as the Feed
--              picks it) and whether he touched it by the week's end;
--   town.bands the same guesses for everyone, in 10% bands, against the share really touched;
--   town.weeks the last 8 weeks: cards the Feed lifted for a person against all other cards, and how many were touched.
--
-- Neighbours appear only in Town totals. A guess is the Feed's chance shown as a share: the Feed counts 0.3 as an open on
-- every card (feed-learns 06), so 0.3 or more is 100%. Touched is any tap the Feed learns from (an open, a Heart, Going,
-- a share, a comment, a photo, place, map or link tap). A card touched before the week is not new and is left out.
--
-- The Feed's chance moves into private.key_chances, so the Feed and this page read one formula; my_learned is otherwise
-- word for word what feed_learns_from_taps made it.
--
-- Roll back: drop function public.feed_graph(date); drop function private.graph_guesses(timestamptz, timestamptz);
-- my_learned as 20261127062114_feed_learns_from_taps.sql makes it; then drop function private.key_chances(timestamptz,
-- uuid, uuid[]).

create function private.key_chances(p_now timestamptz, p_user uuid, p_ids uuid[])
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
revoke execute on function private.key_chances(timestamptz, uuid, uuid[]) from public, anon, authenticated;

create or replace function private.my_learned(p_now timestamptz, p_ids uuid[])
returns table (item_id uuid, up float8, down float8, kind text, name text)
language sql
stable
security definer
set search_path = ''
as $$
  with best as (
    -- One key per card, its best: a key the caller never met counts as the Town's rate, so a card sinks only when
    -- every key it carries does.
    select distinct on (m.item_id) m.*
    from private.key_chances(p_now, auth.uid(), p_ids) m
    order by m.item_id, m.up - m.down desc, m.kind, m.key
  )
  select x.* from (
    select b.item_id, b.up, b.down, b.kind,
           case b.kind
             when 'host' then coalesce((select c.name from public.clubs c where c.id::text = b.key),
                                       (select p.display_name from public.town_profiles p where p.user_id::text = b.key),
                                       b.key)
             -- As "Saint John's Soccer"; a team with no row is named by the card's host (town-feed 39).
             when 'team' then coalesce((select t.short_name from public.teams t where t.id = split_part(b.key, '|', 1))
                                         || ' ' || (select e.sport from public.club_events e where e.id = b.item_id),
                                       (select coalesce(c.name, e.source_name) from public.club_events e
                                        left join public.clubs c on c.id = e.club_id where e.id = b.item_id))
             when 'place' then (select pl.name from public.places pl where pl.entry_id = b.key order by pl.name limit 1)
             else b.key
           end as name
    from best b
    where b.up > 0 or b.down > 0
  ) x
  -- Every reason line names its key.
  where x.name is not null
$$;

-- Each person's cards new to them in [p_from, p_to): first seen in the Feed then, not touched before p_from. Their guess
-- at p_from (best key), and whether they touched it by p_to.
create function private.graph_guesses(p_from timestamptz, p_to timestamptz)
returns table (user_id uuid, item_id uuid, kind text, key text, guess float8, lifted boolean, touched boolean)
language sql
stable
set search_path = ''
as $$
  with seen as (
    select a.user_id, a.item_id from public.feed_actions a
    where a.action = 'view' and a.at >= p_from and a.at < p_to
    union
    select v.user_id, v.item_id from public.news_views v where v.at >= p_from and v.at < p_to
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
revoke execute on function private.graph_guesses(timestamptz, timestamptz) from public, anon, authenticated;

create function public.feed_graph(p_week date default null)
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
  guesses as (select g.* from week, private.graph_guesses(week.starts, week.ends) g),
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
    from guesses g
    left join public.club_events e on e.id = g.item_id
    left join public.board_items b on b.id = g.item_id
    where g.user_id = auth.uid()
  ),
  bands as (
    select least(9, floor(g.guess * 10))::int as band, count(*) as cards, count(*) filter (where g.touched) as touched
    from guesses g where g.guess is not null group by 1
  ),
  weeks as (
    select w.day, count(*) filter (where g.lifted) as lifted, count(*) filter (where g.lifted and g.touched) as lifted_touched,
           count(*) filter (where not g.lifted) as other, count(*) filter (where not g.lifted and g.touched) as other_touched
    from week,
         lateral (select (week.day - 7 * i)::date as day from generate_series(0, 7) i) w
         left join lateral private.graph_guesses(w.day::timestamp at time zone 'America/Chicago',
                                                 least(now(), (w.day + 7)::timestamp at time zone 'America/Chicago')) g on true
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
revoke execute on function public.feed_graph(date) from public, anon;
grant execute on function public.feed_graph(date) to authenticated;
-- The Monday page reads it with the read-only role (BP app's bp_db.sql), which reads every table already, as Jesse's
-- account: set_config('request.jwt.claims', …) in the same statement. Live only; the tests have no such role.
do $$ begin
  if exists (select 1 from pg_roles where rolname = 'supabase_read_only_user') then
    grant execute on function public.feed_graph(date) to supabase_read_only_user;
  end if;
end $$;
