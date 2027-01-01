-- The local teams that play, under a game's Host (BP app team-pages 15; Jesse, 2026-12-31: "Yes to both"). An Event's
-- card carries one row for each team in the app that plays in it, so its page opens with them and reads nothing more.
--
--   private.event_teams(ids)  New: for each Event, the sports with a page here that it belongs to, by the kept pairs
--                             (private.activity_events, 20261230172700), so the rows always agree with each team's own
--                             schedule. A co-op gives each of its schools with a page. The home side first, then A to Z.
--                             Each: the activity's id and name, a town team's town, and its team as `team_season` says it.
--   private.event_cards(ids)  supabase/event_cards.sql's, with `teams`: those rows, [] for none.
--
-- Only adds: an app from before this skips the key.
-- Roll back: private.event_cards from the migration before this one that makes it, then
-- `drop function private.event_teams(uuid[])`.

create function private.event_teams(p_events uuid[])
returns table (event_id uuid, teams jsonb)
language sql
stable
security definer
set search_path = ''
as $$
  select k.event_id,
         jsonb_agg(jsonb_build_object(
           'id', a.id, 'name', a.name, 'town', t.town,
           'team', jsonb_build_object('id', t.uuid, 'slug', t.id, 'name', coalesce(t.school_name, t.name),
                                      'short', t.short_name, 'logo', t.logo_url, 'colors', t.colors))
           order by least(array_position(s.teams, coalesce(a.fielded_by, a.team_id)), array_position(s.teams, a.coop)),
                    t.short_name, a.name, a.id)
  from private.activity_events k
  join public.team_activities a on a.id = k.activity_id and a.kind = 'sport'
  join public.teams t on t.id = a.team_id and t.local
  join public.club_events e on e.id = k.event_id
  cross join lateral (select array_remove(array_append(coalesce(e.team_ids, '{}'), e.activity_team), null)
                             || coalesce(e.meet_teams, '{}') as teams) s
  where k.event_id = any (p_events)
  group by k.event_id
$$;
revoke all on function private.event_teams(uuid[]) from public;
grant execute on function private.event_teams(uuid[]) to anon, authenticated;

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
                                    then private.event_group(e.source_name, e.place_entry_id, e.title) end) as group_id,
           public.meeting_board(e) as board,
           -- Whose card it is (business-accounts 09): posted as a Place, that Place, its logo; posted as an Organizer's
           -- page, that page by its source name; else the source, the neighbour who posted it and its venue.
           case when e.as_page is not null then (select pg.source_name from public.town_pages pg where pg.id = e.as_page)
                else e.source_name end as host_source,
           case when e.as_place is null and e.as_page is null then e.submitted_by end as host_by,
           -- A game's venue is only where it is played, never who puts it on (BP app watch-every-place 83): Albany's game
           -- at Saint John's said Saint John's. A game whose team has no page here has no page to open.
           coalesce(e.as_place, case when cardinality(e.team_ids) = 2 and e.sport is not null then null
                                     else e.place_entry_id end) as host_place
    from public.club_events e
    where e.id = any (p_events)
  ),
  -- Each host's page once, not once per Event (data-audit 08): 841 Events have about 135 different hosts, and
  -- `private.card_host` once per Event took 1 of the calendar's 1.8 s. Null for a Group's Event and one not approved.
  host_pages as materialized (
    select jsonb_object_agg(k.host, private.card_host(k.board, k.host_source, k.host_by, k.host_place)) as pages
    from (select distinct jsonb_build_array(e.board, e.host_source, e.host_by, e.host_place)::text as host,
                 e.board, e.host_source, e.host_by, e.host_place
          from ev e
          where e.club_id is null and e.status = 'approved') k
  ),
  -- Each host's picture once, and all of them before any Event's picture. The host picture is read as
  -- its owner and the Event picture as the caller, so asking for both on every row makes Postgres 18 plan
  -- their shared place_picture again each time: 124 ms against 46 for 200 Events (PGlite, 2026-11-02).
  hosts as materialized (
    select jsonb_object_agg(k.host, private.host_picture(k.source_name, k.own_entry_id)) as pictures
    from (select distinct jsonb_build_array(e.host_source, coalesce(c.own_entry_id, e.as_place))::text as host,
                 e.host_source as source_name, coalesce(c.own_entry_id, e.as_place) as own_entry_id
          from ev e
          left join public.clubs c on c.id = e.group_id) k
  )
  select e.id,
         jsonb_build_object(
           'id', e.id,
           'title', e.title,
           'event_date', e.event_date,
           'start_time', e.start_time,
           -- Where, in its own words; blank, the name and address of the place it's at, when its spot is that place's
           -- (inside-cards 40): "St. Joseph Catholic School, 32 W Minnesota St, St. Joseph", never a host somewhere else.
           'location', coalesce(nullif(btrim(e.location), ''), at_place.line),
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
           'host_picture', h.pictures -> jsonb_build_array(e.host_source, coalesce(c.own_entry_id, e.as_place))::text,
           -- Whose page the host's mark opens (codebase-health-3 10): the host `event_host` names first, as a Following row
           -- (target_type, target_id, name, kind, picture, picture_kind), null when it has none. The card opens it with no read.
           'host', case when e.club_id is null and e.status = 'approved'
                        then hp.pages -> jsonb_build_array(e.board, e.host_source, e.host_by, e.host_place)::text end,
           -- The local teams that play in it (BP app team-pages 15), each a row under the Host on its page; empty for none.
           'teams', coalesce(et.teams, '[]'::jsonb),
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
           -- The last day to sign up, as its source said it: the Event page's line under the price, "Sign up by
           -- Thu, Dec 3" and "Sign-up closed" after it (watch-every-place 51).
           'signup_by', e.signup_by,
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
           -- Asked only of a game: anything else has none, and the photo half of `event_game` cost 80 ms for 841 Events.
           -- Whether it is a Big game (importance 4 or 5), which keeps the split card in the Town feed (game-card 48).
           'game', case when cardinality(e.team_ids) = 2 and e.sport is not null
                        then private.event_game(e.sport, e.team_ids, e.occasion)
                               || jsonb_build_object('final', e.final_score, 'live', e.live_score, 'plays', e.scoring_plays,
                                                     'big', coalesce(e.importance, 0) >= 4) end,
           -- Up to three friends Going, newest Going first (town-feed 28).
           'friends_going', coalesce(fg.people, '[]'::jsonb),
           -- How its series repeats ("Every Sunday"), the Event page's day row from every door (inside-cards 23).
           'recurrence', sr.recurrence,
           -- Only its poster's friends may see it (BP app backlog 101): Share sends it only from its poster, to a friend.
           'friends_only', e.friends_only)
  from ev e
  left join public.clubs c on c.id = e.group_id
  left join private.friends_going(p_events) fg on fg.event_id = e.id
  left join private.card_going(p_events) gc on gc.event_id = e.id
  left join private.series_repeats(p_events) sr on sr.id = e.id
  left join private.event_teams(p_events) et on et.event_id = e.id
  left join lateral (
    select p.name || coalesce(', ' || nullif(regexp_replace(p.address, '(,\s*(MN|Minnesota)(\s+\d{5}(-\d{4})?)?)?(,\s*USA)?\s*$', '', 'i'), ''), '') as line
    from public.places p
    where nullif(btrim(e.location), '') is null and e.no_place is not true
      and p.entry_id = coalesce(e.as_place, e.place_entry_id)
      and abs(p.lat - e.lat) < 0.001 and abs(p.lon - e.lng) < 0.0015
    limit 1
  ) at_place on true
  cross join hosts h
  cross join host_pages hp
$$;
