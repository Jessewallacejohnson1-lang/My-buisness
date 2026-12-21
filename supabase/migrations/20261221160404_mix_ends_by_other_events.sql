-- The mix's 12 rule counts the Events that are not games (BP app town-feed 94; Jesse's yes at triage, 2026-12-21): a round
-- ended the feed when it held fewer than 12 cards after the game cap, and the cap leaves out a different number of games
-- each draw, so a town with 9 to 11 other Events and some games ended or went on by the draw. get_town_more from
-- 20261218045602_the_mix.sql, its last line and two comments changed; its grants stay.

create or replace function public.get_town_more(p_round int default 0, p_opened uuid[] default '{}',
                                     p_shown uuid[] default '{}', p_now timestamptz default now(),
                                     p_last uuid[] default '{}')
returns table (kind text, id uuid)
language sql
stable
security definer
set search_path = ''
as $$
  with weights as (
    -- The mix's weights (town-feed 92), in one place as the recipe's are. Changing one is a migration.
    --   new        an Event not in the list above (not yet at its show-from day): x 3, never a game
    --   listTop    one from the list: x 2 at its top, down to
    --   listEnd    x 1 at its end (the list's order is already the reader's own score); a new game's too
    --   days       how far ahead, as the later read's `laterDays`
    --   gameEvery  at most one card in 5 a game, as the list keeps News (`newsEvery`)
    --   seam       none of the last 20 shown in the next round's first 20 spots; half the other Events when fewer
    --   fewest     a round of fewer than 12 Events that are not games shows once: 5 Events on repeat is not a feed
    select '{"new":3,"listTop":2,"listEnd":1,"days":30,"gameEvery":5,"seam":20,"fewest":12}'::jsonb as w
  ),
  town as (
    select (p_now at time zone 'America/Chicago')::date as today
  ),
  -- Each id the phone sent, once, at its first place.
  sent as (
    select s.id, min(s.n) as n from unnest(coalesce(p_shown, '{}')) with ordinality s(id, n) group by s.id
  ),
  -- Each from its own row: approved, an Event, not called off, no final in, its end (else its day's end) still to come,
  -- and starting within the 30 days. New to you: not yet at its show-from day, so not in the list. A game as
  -- private.event_game calls one: two teams and a sport. Its host as the Town feed keys one, else itself.
  events as materialized (
    select e.id, s.n,
           coalesce(cardinality(e.team_ids) = 2 and e.sport is not null, false) as game,
           town.today < coalesce(e.shows_from, e.event_date - 14) as fresh,
           coalesce(e.club_id::text, e.source_name, e.submitted_by::text, e.id::text) as host
    from sent s
    join public.club_events e on e.id = s.id
    cross join town
    cross join weights
    where e.status = 'approved' and e.kind = 'event' and e.cancelled_at is null and e.final_score is null
      and e.event_date <= town.today + (w->>'days')::int
      and coalesce(e.end_at, (e.event_date + 1)::timestamp at time zone 'America/Chicago') > p_now
  ),
  -- Not interested, Mute and Report, as the list keeps them out (private.events_hidden_by): one taken out past the line
  -- leaves every round.
  kept as materialized (
    select e.* from events e
    where e.id not in (select h.id from private.events_hidden_by(array(select x.id from events x)) h(id))
  ),
  -- How many first spots the seam keeps: `seam`, or half the round's other Events when fewer than twice that.
  sizes as (
    select count(*) filter (where not k.game) as others,
           least((select (w->>'seam')::int from weights), count(*) filter (where not k.game) / 2) as seam
    from kept k
  ),
  -- What the seam holds back: the last of p_last (the column's last shown, in its order), as many as it keeps spots.
  held_back as (
    select l.id from unnest(coalesce(p_last, '{}')) with ordinality l(id, n), sizes z
    where l.n > cardinality(coalesce(p_last, '{}')) - z.seam
  ),
  -- A draw for each, new at each read and the same for the same read (p_now, the reader, the round, the Event), so the
  -- function stays stable and a story can pin p_now: an exponential draw over its weight, the smallest first, so a
  -- heavier one tends to come earlier and any can come anywhere (a weighted shuffle).
  drawn as (
    select k.*, k.id in (select b.id from held_back b) as held,
           -ln(1 - ('x' || substr(md5(p_now::text || ':' || coalesce(auth.uid()::text, '') || ':' || p_round::text
                                      || ':' || k.id::text), 1, 8))::bit(32)::bigint::float8 / 4294967296)
             / case when k.fresh and k.game then (w->>'listEnd')::float8
                    when k.fresh then (w->>'new')::float8
                    else (w->>'listTop')::float8 - ((w->>'listTop')::float8 - (w->>'listEnd')::float8)
                           * (row_number() over (partition by k.fresh order by k.n) - 1)::float8
                           / greatest(count(*) over (partition by k.fresh) - 1, 1) end as key
    from kept k
    cross join weights
  ),
  -- The seam: its spots go to what is drawn before the seam-th Event not held back that isn't a game; what is held
  -- back, and what is drawn after that, comes behind them, each by its draw. Nothing held back, no seam.
  cut as (
    select case when not exists (select 1 from held_back) then '-infinity'::float8
                else coalesce((select f.key
                               from (select d.key, row_number() over (order by d.key, d.id) as nth
                                     from drawn d where not d.held and not d.game) f
                               where f.nth = z.seam), 'infinity'::float8) end as key,
           case when exists (select 1 from held_back) then z.seam else 0 end as spots
    from sizes z
  ),
  lined as (
    select d.*, x.behind, row_number() over (partition by d.game order by x.behind, d.key, d.id) as nth
    from drawn d
    cross join cut c
    cross join lateral (select d.held or d.key > c.key as behind) x
  ),
  -- At most one card in 5 a game, as the list keeps News (`newsEvery`): game i goes at spot every * i + the most of
  -- (want_j - every * j) over the games drawn before it, `want` being its spot with no cap. One that would fall past the
  -- last other Event waits for the next round, where its draw is new.
  game_spots as (
    select g.id, g.nth as i, g.spot
    from (select g.*, (w->>'gameEvery')::int * g.nth + max(g.want - (w->>'gameEvery')::int * g.nth) over (order by g.nth) as spot
          from (select l.id, l.nth,
                       (select count(*) from lined o
                        where not o.game and (o.behind, o.key, o.id) < (l.behind, l.key, l.id)) + l.nth as want
                from lined l
                where l.game) g
          cross join weights) g
    where g.spot - g.nth <= (select z.others from sizes z)
  ),
  -- Every card at its spot: the other Events in their order, each after the games placed above it.
  spots as (
    select l.id, l.host, l.game, l.nth + (select count(*) from game_spots g where g.spot - g.i < l.nth) as spot
    from lined l
    where not l.game
    union all
    select l.id, l.host, l.game, g.spot
    from lined l
    join game_spots g on g.id = l.id
  ),
  -- Never the same host twice in a row (town-feed 66), as in the list: each spot keeps its lane, so a game keeps its
  -- spot and nothing crosses the seam (lanes 1 and 3 before it, 0 and 2 after).
  in_a_row as (
    select array_agg(s.id order by s.spot) as ids,
           private.never_two_in_a_row(array_agg(s.who order by s.spot),
                                      array_agg(case when s.spot <= c.spots then 1 else 0 end
                                                + case when s.game then 2 else 0 end order by s.spot)) as pick
    from (select s.*, dense_rank() over (order by s.host)::int as who from spots s) s
    cross join cut c
  ),
  ordered as (
    select i.id, k.spot
    from in_a_row a, unnest(a.ids) with ordinality i(id, n), unnest(a.pick) with ordinality k(pick, spot)
    where k.pick = i.n
  )
  select 'again'::text, o.id
  from ordered o
  -- A round of fewer than 12 Events that are not games shows once, and the feed ends there. Counted before the game
  -- cap, which leaves out a different number of games each draw, so the answer is the same on every draw.
  where p_round = 0 or (select z.others from sizes z) >= (select (w->>'fewest')::int from weights)
  order by o.spot;
$$;
revoke execute on function public.get_town_more(int, uuid[], uuid[], timestamptz, uuid[]) from public;
grant execute on function public.get_town_more(int, uuid[], uuid[], timestamptz, uuid[]) to anon, authenticated;
