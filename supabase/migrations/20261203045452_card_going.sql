-- A card's Going count, read once for every card (feed-learns 14, after Ship). 20261203035605_neighbours_count.sql's
-- private.going_count looked through every account for each card: with 5,000 people GitHub's speed story read the Town
-- feed in 11.4 yardsticks, over its 10 (run 47037457474). The same count, now worked out for all the cards in one read.
--
--   private.card_going(ids)  New: each Event's Going count as a card shows it, neighbours with admin and always the
--                            caller's own Going (20261203035605_neighbours_count.sql's rule).
--   private.going_count(e)   The same count for one Event, read from card_going.
--   private.event_cards(ids) 20261201185804_card_host.sql's, its `going_count` from card_going.
--
-- Roll back: 20261201185804_card_host.sql's private.event_cards, 20261203035605_neighbours_count.sql's
-- private.going_count, then `drop function private.card_going(uuid[])`.

create function private.card_going(p_events uuid[])
returns table (event_id uuid, n int)
language sql
stable
security definer
set search_path = ''
as $$
  select r.event_id, count(*)::int
  from public.event_rsvps r
  left join private.neighbours n on n.id = r.user_id
  where r.event_id = any (p_events)
    and (n.id is not null or r.user_id = auth.uid())
  group by 1
$$;
revoke all on function private.card_going(uuid[]) from public;
grant execute on function private.card_going(uuid[]) to anon, authenticated;

create or replace function private.going_count(p_event uuid)
returns int
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select g.n from private.card_going(array[p_event]) g), 0)
$$;

create or replace function private.event_cards(p_events uuid[])
returns table (id uuid, card jsonb)
language sql
stable
security invoker
set search_path = ''
as $$
  -- The group that posted it, else, for a found Event, the group it was found for: worked out once per
  -- Event (kept, as the Town feed's `shown` is), never once per group the join tries.
  with ev as materialized (
    select e.*,
           coalesce(e.club_id, case when e.submitted_by is null and e.source_name is not null
                                    then private.event_group(e.source_name, e.place_entry_id, e.title) end) as group_id
    from public.club_events e
    where e.id = any (p_events)
  ),
  -- Each host's picture once, and all of them before any Event's picture. The host picture is read as
  -- its owner and the Event picture as the caller, so asking for both on every row makes Postgres 18 plan
  -- their shared place_picture again each time: 124 ms against 46 for 200 Events (PGlite, 2026-11-02).
  hosts as materialized (
    select jsonb_object_agg(k.host, private.host_picture(k.source_name, k.own_entry_id)) as pictures
    from (select distinct jsonb_build_array(e.source_name, c.own_entry_id)::text as host, e.source_name, c.own_entry_id
          from ev e
          left join public.clubs c on c.id = e.group_id) k
  )
  select e.id,
         jsonb_build_object(
           'id', e.id,
           'title', e.title,
           'event_date', e.event_date,
           'start_time', e.start_time,
           'location', e.location,
           'image_url', e.image_url,
           'category', e.category,
           'club_name', c.name,
           'source_name', e.source_name,
           'end_at', e.end_at,
           'all_day', e.all_day,
           'created_at', e.created_at,
           'going_count', coalesce(gc.n, 0),
           'going', exists (select 1 from public.event_rsvps r where r.event_id = e.id and r.user_id = auth.uid()),
           'cancelled', e.cancelled_at is not null,
           -- The Heart, which is a save now (inside-cards 16): every account's, and whether the caller gave one. Every
           -- door to the Event page knows it, so a heart shows the same from the feed, the bell, Going and Liked.
           'heart_count', private.heart_count(e.id),
           'hearted', exists (select 1 from public.event_likes l where l.event_id = e.id and l.user_id = auth.uid()),
           -- A photo of what it is, else its place's picture (event-photos 07).
           'place_picture', public.event_picture(e.id),
           -- Who puts it on, its logo first (Jesse, 2026-10-23).
           'host_picture', h.pictures -> jsonb_build_array(e.source_name, c.own_entry_id)::text,
           -- Whose page the host's mark opens (codebase-health-3 10): the host `event_host` names first, as a Following row
           -- (target_type, target_id, name, kind, picture, picture_kind), null when it has none. The card opens it with no read.
           'host', private.card_host(e.id),
           -- The businesses it was made with, in order (town-feed 58): each place's id, name and picture.
           'collabs', (select coalesce(jsonb_agg(jsonb_build_object('id', pl.id, 'entry_id', pl.entry_id, 'name', pl.name,
                                                                    'picture', public.place_picture(pl.entry_id)) order by k.n), '[]'::jsonb)
                       from unnest(e.collab_entry_ids) with ordinality k(entry, n)
                       join public.places pl on pl.entry_id = k.entry
                       -- Never its host again, whoever set the list: the stack would show one logo twice.
                       where pl.name is distinct from e.source_name),
           'description', e.description,
           -- What it costs, as words (inside-cards 14): the Event page's price line, absent when unknown.
           'price', e.price,
           -- Who it's for by age as a source said it, "21+" or "Ages 6–14" (inside-cards 30): the Event page's price
           -- line and the Town card's time line show it like a LEGO box's "18+", nothing when unknown.
           'ages', e.ages,
           -- Where it is on the map, or at no one place (Online, a bare town, several places): what its page's Map and
           -- a held card's View on Map do, known with the card, offline too (inside-cards 19, review).
           'lat', e.lat,
           'lng', e.lng,
           'no_place', e.no_place,
           -- What it is, in one to three words (event-card 05).
           'what', e.what,
           -- Whether it's a real happening, the one meaning of live and "Now" (town-feed 41).
           'live_kind', private.is_live_kind(e.what, e.title, e.importance, e.all_day, e.start_time, e.event_date, e.end_at,
                                             e.sport is not null and e.team_ids is not null),
           -- The newest of those friends' Going, which brings a seen card back (town-feed 41).
           'friends_going_at', fg.last_at,
           -- The page it was found on, the Event page's link under About (Jesse, 2026-10-27).
           'source_url', e.source_url,
           -- A game between two teams (game-card 01): its teams, host first, its final, live score and plays.
           'game', private.event_game(e.sport, e.team_ids, e.occasion)
                     || jsonb_build_object('final', e.final_score, 'live', e.live_score, 'plays', e.scoring_plays),
           -- Up to three friends Going, newest Going first (town-feed 28).
           'friends_going', coalesce(fg.people, '[]'::jsonb),
           -- How its series repeats ("Every Sunday"), the Event page's day row from every door (inside-cards 23).
           'recurrence', sr.recurrence)
  from ev e
  left join public.clubs c on c.id = e.group_id
  left join private.friends_going(p_events) fg on fg.event_id = e.id
  left join private.card_going(p_events) gc on gc.event_id = e.id
  left join private.series_repeats(p_events) sr on sr.id = e.id
  cross join hosts h
$$;
