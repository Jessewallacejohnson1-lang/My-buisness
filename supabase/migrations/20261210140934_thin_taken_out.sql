-- BP app thin-places 03 (Jesse's yes, 2026-12-10): a Thin place can be taken out. A business Place that is mostly
-- empty and gives the Town nothing (the thin-places map's rule) gets places.thin_at; it then leaves Search's browse,
-- Follow's circles (the app reads the column, `POI.thinAt`) and the places at the Town feed's end (get_town_more,
-- below), while typing in Search still finds it and its page still opens: the read policy stays closed_at's alone.
-- This migration marks no Place (04 does). The way back empties thin_at.
--
-- get_town_more is 20261125031320_places_take_turns.sql's, but: `and p.thin_at is null` in to_try.
-- Roll back: create get_town_more again from 20261125031320_places_take_turns.sql; alter table public.places drop column thin_at.

alter table public.places add column thin_at timestamptz;

comment on column public.places.thin_at is
  'When it was taken out as a Thin place (BP app thin-places map): out of browse, still found by typing. Null: shows.';

create or replace function public.get_town_more(p_round int default 0, p_opened uuid[] default '{}',
                                                p_shown uuid[] default '{}', p_now timestamptz default now())
returns table (kind text, id uuid)
language sql
stable
security definer
set search_path = ''
as $$
  with me as (
    select coalesce(auth.uid()::text, '') as uid
  ),
  to_try as (
    select p.id, l.feed, l.spot,
           exists (select 1 from public.town_follows f
                   where f.follower_id = auth.uid() and f.target_type = 'place' and f.target_id = p.id) as mine,
           (select count(*) from public.town_follows f where f.target_type = 'place' and f.target_id = p.id) as follows,
           p.id = any(coalesce(p_opened, '{}')) as opened
    from public.places p left join private.place_lines l on l.place_id = p.id
    where p.search_logo->>'url' is not null and p.closed_at is null and p.thin_at is null
      and not exists (select 1 from public.feed_mutes m where m.user_id = auth.uid() and m.host = p.name)
  ),
  placed as (
    select 'place'::text as kind, p.id,
           row_number() over (order by
             case when p_round = 0 then not p.mine else p.opened end,
             case when p_round = 0 then p.feed end nulls last,
             case when p_round = 0 and p.feed is not null then md5(p_now::text || me.uid || p.id::text) end,
             case when p_round = 0 then p.spot end nulls last,
             case when p_round = 0 then -p.follows end,
             md5(p_round::text || me.uid || p.id::text)) as n
    from to_try p, me
  ),
  -- Repeats: in a later round only, as many as there are groups of 3 places, and only of what the phone's
  -- list shows (p_shown), so each one can be drawn.
  recent as (
    select e.id from public.club_events e
    where p_round > 0 and e.id = any(coalesce(p_shown, '{}'))
      and e.status = 'approved' and e.kind = 'event' and e.cancelled_at is null
      and e.created_at > p_now - interval '7 days'
    union all
    select b.id from public.board_items b
    where p_round > 0 and b.id = any(coalesce(p_shown, '{}')) and b.status = 'published'
      and b.published_at > p_now - interval '7 days' and b.published_at <= p_now
  ),
  again as (
    select 'again'::text as kind, r.id, row_number() over (order by md5(p_round::text || r.id::text)) as n
    from recent r
  )
  select x.kind, x.id from (
    -- Places fill three of every four spots, a repeat the fourth.
    select p.kind, p.id, (p.n - 1) / 3 * 4 + (p.n - 1) % 3 as spot from placed p
    union all
    select a.kind, a.id, (a.n - 1) * 4 + 3 from again a
    where a.n <= (select (count(*) + 2) / 3 from placed)
  ) x
  order by x.spot;
$$;
