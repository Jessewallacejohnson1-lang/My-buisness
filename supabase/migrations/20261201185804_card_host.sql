-- The Event card carries its host's page (BP app codebase-health-3 10, spec J). A tap on a Town card's host mark read
-- `event_host` with a wait of up to a second before it opened anything, and the Event page drew its host row only after
-- the same read. Now `private.card_host` works out the host once, the card sends it as `host`, and the app opens it with
-- no read. `event_host` takes its host row from the same function, so the two can't disagree; it stays for builds that
-- still read it, and goes in a later migration once Jesse's phone runs the build that doesn't.

-- The host `event_host` named first (20261116140823), as one Following row: a board, the City's page, the person who
-- posted it, another Town page, the source's place, a local school, else its venue. Null for a Group's Event (its card
-- opens the Group) and for one not approved. Security definer: `sources` and `host_entries` are closed to the caller.
create or replace function private.card_host(p_event uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('target_type', h.target_type, 'target_id', h.target_id, 'name', h.name, 'kind', h.kind,
                            'picture', h.picture, 'picture_kind', h.picture_kind)
  from public.club_events e
  cross join lateral (
      select 'board'::text, b.id, b.name, b.city_name, null::text, null::text, 0
      from public.city_boards b
      where b.id = public.meeting_board(e)
      union all
      -- The City's own meetings name the City; every other page of the Event's source comes before its venue.
      select 'page'::text, pg.id, pg.name, pg.kind, coalesce(pic ->> 'url', pg.picture),
             case when pic is null then pg.picture_kind else pic ->> 'kind' end, case pg.slug when 'city' then 1 else 3 end
      from public.town_pages pg
      cross join lateral (select private.host_picture(pg.source_name, null) as pic) pp
      where lower(pg.source_name) = lower(e.source_name)
      union all
      select 'profile'::text, p.user_id, p.display_name, null::text, p.avatar_url, 'photo'::text, 2
      from public.town_profiles p
      where p.user_id = e.submitted_by and private.findable(e.submitted_by)
      union all
      -- The place the card's mark is, found by the source's name as `private.host_picture` finds it, then the venue.
      select 'place'::text, pl.id, pl.name, pl.primary_type, pic ->> 'url', pic ->> 'kind', 4
      from public.places pl
      cross join lateral (select private.entry_picture(pl.entry_id) as pic) pp
      where pl.entry_id = coalesce((select h.entry_id from public.host_entries h where h.name = e.source_name),
                                   (select s.entry_id from public.sources s where s.name = e.source_name
                                     order by s.entry_id limit 1))
      union all
      -- A school's own Event: the school's page, with the card's picture (inside-cards 33).
      select 'team'::text, t.uuid, coalesce(t.school_name, t.name), null::text, coalesce(pic ->> 'url', t.logo_url),
             case when pic ->> 'url' is not null then pic ->> 'kind' when t.logo_url is not null then 'logo' end, 5
      from public.teams t
      cross join lateral (select private.host_picture(e.source_name, null) as pic) pp
      where t.local and lower(e.source_name) in (select lower(n) from unnest(t.school_name || t.aliases) n)
      union all
      select 'place'::text, pl.id, pl.name, pl.primary_type, pic ->> 'url', pic ->> 'kind', 6
      from public.places pl
      cross join lateral (select private.entry_picture(pl.entry_id) as pic) pp
      where pl.entry_id = e.place_entry_id
      order by 7, 3
      limit 1
    ) h (target_type, target_id, name, kind, picture, picture_kind, rank)
  where e.id = p_event and e.club_id is null and e.status = 'approved'
$$;

revoke execute on function private.card_host(uuid) from public;
grant execute on function private.card_host(uuid) to anon, authenticated;

-- 20261116140823_school_events_name_school.sql, its host row now from private.card_host.
create or replace function public.event_host(p_event uuid)
returns table (target_type text, target_id uuid, name text, kind text, picture text, picture_kind text,
               friend boolean)
language sql
stable
security definer
set search_path = ''
as $$
  -- Each target once, the host's row first: a list that names its host again adds no second row.
  select y.target_type, y.target_id, y.name, y.kind, y.picture, y.picture_kind, y.friend
  from (
  select distinct on (x.target_id) x.*
  from (
    select h ->> 'target_type', (h ->> 'target_id')::uuid, h ->> 'name', h ->> 'kind', h ->> 'picture', h ->> 'picture_kind',
           h ->> 'target_type' = 'profile' and auth.uid() is not null
             and private.relation(auth.uid(), (h ->> 'target_id')::uuid) = 'friends' as friend,
           0::bigint as ord
    from (select private.card_host(p_event) as h) c
    where c.h is not null
    union all
    -- The places it was made with (town-feed 58), after the host.
    select 'place'::text, pl.id, pl.name, pl.primary_type, pic ->> 'url', pic ->> 'kind', false, k.n
    from public.club_events e
    cross join lateral unnest(e.collab_entry_ids) with ordinality k(entry, n)
    join public.places pl on pl.entry_id = k.entry
    cross join lateral (select public.place_picture(pl.entry_id) as pic) pp
    where e.id = p_event and e.club_id is null and e.status = 'approved'
  ) x (target_type, target_id, name, kind, picture, picture_kind, friend, ord)
  order by x.target_id, x.ord
  ) y
  order by y.ord
$$;

-- 20261125195811_importance_one_to_five.sql, the card now carrying its host (`host`).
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
           'going_count', private.going_count(e.id),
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
  left join private.series_repeats(p_events) sr on sr.id = e.id
  cross join hosts h
$$;
