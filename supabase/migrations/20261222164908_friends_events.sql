-- Friends Events (BP app backlog 101; Jesse, 2026-12-22: "yes to all"). A neighbour's New event can be for Friends: only
-- they and their friends see it, everywhere. The "read events" rule already hides a Friends row from everyone else in every
-- read that runs as the reader (the Town feed, the Event page, the map, Going, Liked). This adds what that rule doesn't reach:
--   1. claim_submit takes a Friends Event (a Group's Event and a Place's stay as they were: never Friends).
--   2. private.sees_group_event, the test the reads that skip the rule ask (who's Going, the going chat, chat cards and
--      sends, Going itself), also asks Friends; and a Heart asks it as Going does.
--   3. An unfriend or a block takes each one's Going and Heart off the other's Friends Events: their alerts and chats stop.
--   4. The Event calendar shows a Friends Event to its poster's friends; its signed-out copy (and the town file) never.
--      Its For you order reads them too.
--   5. Each Event card says friends_only, so Share sends one only from its poster, one to one, with no website link.
-- Stories: tests/friends_events.test.mjs.

-- 1. 20261207174702_post_as_place.sql's, its Event line taking a Friends Event with no Group.
create or replace function public.claim_submit(p_event uuid, p_user uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_photo text := '^https://lxdgwhvqjqmqliobwjpi\.supabase\.co/storage/v1/object/public/event-images/'
                  || p_user::text || '/[0-9a-f-]+\.jpg$';
  -- A post's later photos: <its id>-2.jpg to -10.jpg in the poster's own folder (town-feed 46).
  v_more text := '^https://lxdgwhvqjqmqliobwjpi\.supabase\.co/storage/v1/object/public/event-images/' || p_user::text || '/';
  v_claimed boolean;
  v_place text;  -- business-accounts 09: who it is from, when a Place or an Organizer's page
  v_page uuid;
begin
  select e.as_place, e.as_page into v_place, v_page
  from public.club_events e where e.id = p_event and e.submitted_by = p_user;
  -- business-accounts 09: only someone who runs it posts as it, and the day's 10 are the Place's (one lock per Place).
  if not private.runs_as(p_user, v_place, v_page) then
    return false;
  end if;
  perform pg_advisory_xact_lock(hashtextextended('claim_submit:' || coalesce(v_place, v_page::text, p_user::text), 0));
  if (select count(*) from public.club_events
      where checked_at > now() - interval '24 hours'
        and case when v_place is not null then as_place = v_place
                 when v_page is not null then as_page = v_page
                 else submitted_by = p_user and as_place is null and as_page is null end) >= 10 then
    return false;
  end if;
  with c as (
    update public.club_events e
    set checked_at = now(),
        tagged = (select array_agg(x.id order by x.n)
                  from (select u.id, min(u.n) as n from unnest(e.tagged) with ordinality as u(id, n) group by u.id) x
                  where exists (select 1 from private.friendships f
                                where f.a = least(p_user, x.id) and f.b = greatest(p_user, x.id))),
        at_names = private.checked_at_names(p_user, e.title, e.at_names)
    where e.id = p_event and e.submitted_by = p_user and e.status = 'pending' and e.checked_at is null
      and (
        (e.kind = 'event' and (not e.friends_only or e.club_id is null) and e.tagged is null and e.at_names is null)
        or (e.kind = 'post' and e.event_date is null and e.start_time is null and e.end_at is null
            and not e.all_day and (btrim(e.title) <> '' or e.image_url is not null)
            and char_length(e.title) <= 2000 and coalesce(cardinality(e.tagged), 0) <= 20
            and coalesce(jsonb_array_length(e.at_names), 0) <= 20)
      )
      and coalesce(e.category, 'other') = 'other'
      and (e.image_url is null or e.image_url ~ v_photo)
      and (e.more_photos is null
           or (e.kind = 'post' and e.image_url is not null and cardinality(e.more_photos) between 1 and 9
               and (select count(distinct m) from unnest(e.more_photos) m) = cardinality(e.more_photos)
               and not exists (select 1 from unnest(e.more_photos) m where m is null or m !~ (v_more || e.id::text || '-([2-9]|10)\.jpg$'))))
      -- A Group's Event only from someone who may add to it (start-a-group 05).
      and (e.club_id is null or (e.kind = 'event' and private.adds_to_group(e.club_id, p_user)))
      -- business-accounts 09: a Place's own is Public, with no Group and no friends tagged.
      and ((e.as_place is null and e.as_page is null) or (e.club_id is null and not e.friends_only and e.tagged is null))
      and e.source_name is null and e.source_uid is null and e.source_url is null
      and e.place_entry_id is null and e.team_ids is null and e.activity_team is null
      and e.activity_name is null and e.sport is null and e.occasion is null and e.what is null
      and e.importance is null and e.shows_from is null and coalesce(cardinality(e.interests), 0) = 0 and e.interests_tagged_at is null
      and e.lat is null and e.lng is null and coalesce(e.followers_only, false) = false
      and e.cancelled_at is null and e.moved_at is null and e.moved_from is null
      and e.live_score is null and e.final_score is null and e.scoring_plays is null
      and e.review_reason is null and e.rechecked_at is null
      and cardinality(e.collab_entry_ids) = 0 and e.called_off_by is null and e.signups_closed_by is null
      and e.player_stats is null and e.source_words is null and e.importance_signals is null
    returning 1
  )
  select exists (select 1 from c) into v_claimed;
  return v_claimed;
end
$$;


-- 2. 20261123025729_group_event_rule.sql's, with Friends: whoever may see the Event, as the "read events" rule says.
create or replace function private.sees_group_event(p_event uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select not exists (
    select 1 from public.club_events e
    where e.id = p_event and e.submitted_by is distinct from auth.uid()
      and ((e.club_id is not null and not private.sees_members(e.club_id))
           or (e.friends_only and not private.sees_post(e.submitted_by))))
$$;

alter policy "own likes insert" on public.event_likes
  with check ((select auth.uid()) = user_id and private.sees_group_event(event_id));

-- 3.
create function private.friends_events_after_unfriend()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.event_rsvps r using public.club_events e
  where e.id = r.event_id and e.kind = 'event' and e.friends_only
    and ((r.user_id = old.a and e.submitted_by = old.b) or (r.user_id = old.b and e.submitted_by = old.a));
  delete from public.event_likes l using public.club_events e
  where e.id = l.event_id and e.kind = 'event' and e.friends_only
    and ((l.user_id = old.a and e.submitted_by = old.b) or (l.user_id = old.b and e.submitted_by = old.a));
  return null;
end
$$;
revoke all on function private.friends_events_after_unfriend() from public, anon, authenticated;
create trigger friends_events_after_unfriend after delete on private.friendships
  for each row execute function private.friends_events_after_unfriend();

-- 4. 20261207210246_calendar_signed_in_copy.sql's town_calendar_events, less its Friends line.
create or replace function private.town_calendar_events(p_now timestamptz, p_by uuid default null)
returns setof uuid
language sql
stable
security invoker
set search_path = ''
as $$
  select e.id
  from public.club_events e
  cross join (select date_trunc('month', (p_now at time zone 'America/Chicago')::date)::date as first_day) town
  where e.status = 'approved'
    and e.kind = 'event'
    and e.event_date is not null
    and (e.submitted_by is not null or e.source_name is not null)
    -- No Group's post, nothing for followers alone. A Friends Event (backlog 101) only for whoever the "read events"
    -- rule lets read it: its poster and their friends. The signed-out copy leaves it out (`for_all`, below).
    and e.club_id is null
    and not coalesce(e.followers_only, false)
    and e.cancelled_at is null
    -- From the 1st, and a show that began before it and is still on (BP app data-audit 08): its last day is the one
    -- its end falls on, an end before 6 AM counting as the night before, as the app counts it.
    and (e.event_date >= town.first_day
         or (e.end_at at time zone 'America/Chicago' - interval '6 hours')::date >= town.first_day)
    and e.event_date < (town.first_day + interval '12 months')::date
    and (p_by is null or e.submitted_by = p_by)
$$;



-- The copy: 20261208151536_calendar_school_games.sql's, its `for_all` never a Friends Event.
drop function private.town_calendar_copied();
drop function private.town_calendar_fresh(timestamptz);
drop materialized view private.town_calendar_copy;

-- Built with no one signed in (the job has no auth.uid()), in the calendar's order.
create materialized view private.town_calendar_copy as
  with picked as materialized (
    select e.id, e.event_date, e.title, e.submitted_by, e.friends_only
    from public.club_events e
    where e.id in (select private.town_calendar_events(now()))
  ),
  for_all as materialized (
    select s.id from private.events_shown_to(array(select p.id from picked p), now()) s(id)
    except
    select g.id from private.calendar_games_out(array(select p.id from picked p)) g(id)
  )
  select row_number() over (order by p.event_date, p.title, p.id) as ord,
         p.id, p.submitted_by, ec.card,
         -- Built as nobody, so the read rule doesn't hide a Friends Event here: it is never everyone's (backlog 101).
         p.id in (select f.id from for_all f) and not p.friends_only as for_all,
         date_trunc('month', (now() at time zone 'America/Chicago')::date)::date as first_day,
         now() as built_at
  from picked p
  join private.event_cards(array(select x.id from picked x)) ec on ec.id = p.id;
create unique index town_calendar_copy_ord_idx on private.town_calendar_copy (ord);
revoke all on private.town_calendar_copy from public, anon, authenticated;

create function private.town_calendar_fresh(p_now timestamptz)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select abs(extract(epoch from p_now - now())) < 600
     and exists (select 1 from private.town_calendar_copy c
                 where c.first_day = date_trunc('month', (p_now at time zone 'America/Chicago')::date)::date
                   and c.built_at > now() - interval '10 minutes')
$$;
revoke execute on function private.town_calendar_fresh(timestamptz) from public;
grant execute on function private.town_calendar_fresh(timestamptz) to anon, authenticated;

create function private.town_calendar_copied()
returns table (ord bigint, id uuid, submitted_by uuid, card jsonb, for_all boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select c.ord, c.id, c.submitted_by, c.card, c.for_all from private.town_calendar_copy c
$$;
revoke execute on function private.town_calendar_copied() from public;
grant execute on function private.town_calendar_copied() to anon, authenticated;


-- For you: 20261206025514_calendar_for_you.sql's, less its Friends line (it runs as the reader).
create or replace function public.get_calendar_order(p_now timestamptz default now())
returns table (id uuid, points float8, fits boolean)
language sql
stable
security invoker
set search_path = public
as $$
  with days as (
    -- get_town_calendar's public Events, today and the 13 Town days after it.
    select array(
      select e.id
      from public.club_events e
      cross join (select (p_now at time zone 'America/Chicago')::date as today) t
      where e.status = 'approved'
        and e.kind = 'event'
        and e.event_date is not null
        and (e.submitted_by is not null or e.source_name is not null)
        and e.club_id is null
        and not coalesce(e.followers_only, false)
        and e.cancelled_at is null
        and e.event_date >= t.today
        and e.event_date < t.today + 14) as ids
  ),
  picked as (
    select s.id from days d, private.events_shown_to(d.ids, p_now) s(id)
    except
    select h.id from days d, private.events_hidden_by(d.ids) h(id)
  )
  select c.event_id, c.points, c.fits
  from private.event_care(array(select p.id from picked p), p_now) c
$$;
revoke all on function public.get_calendar_order(timestamptz) from public;
grant execute on function public.get_calendar_order(timestamptz) to anon, authenticated;

-- 5. supabase/event_cards.sql, as it is now: 20261222081150_game_card_big.sql's, with `friends_only`.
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
           coalesce(e.as_place, e.place_entry_id) as host_place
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
  left join lateral (
    select p.name || coalesce(', ' || nullif(regexp_replace(p.address, '(,\s*(MN|Minnesota)(\s+\d{5}(-\d{4})?)?)?(,\s*USA)?\s*$', '', 'i'), ''), '') as line
    from public.places p
    where nullif(btrim(e.location), '') is null and e.no_place is not true
      and p.entry_id = e.host_place
      and abs(p.lat - e.lat) < 0.001 and abs(p.lon - e.lng) < 0.0015
    limit 1
  ) at_place on true
  cross join hosts h
  cross join host_pages hp
$$;
