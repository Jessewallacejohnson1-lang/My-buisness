-- "Coming up" leaves out an Event of today that is over (BP app break-it 18; Jesse's yes, 2026-12-25). The City's
-- page, a board's page and its "Next meeting" line, and an Organizer's or College's page tested only the day, so a
-- morning Event stayed under "Coming up" all evening and a board's ended meeting stayed its next one.
--
-- 1. private.event_not_over: an Event's end as the Town feed and the app read it (supabase/town_feed.sql `timed`,
--    BlockParty/Models/EventWhen.swift): its own end; else 2 hours after its start, 3 for a game; else, with no start
--    that reads or all day, the end of its day in the Town. A final in is over, as the app's `isOver` says. Only an
--    Event of today is tested: a later day's wrong end time can't hide it.
-- 2. town_page: 20261215003211_one_place_picture.sql's, with that test on its `events` and on each board's `next`.
-- 3. board_meetings: 20261125195811_importance_one_to_five.sql's, with that test.
-- No table, no column, no row changes.

create or replace function private.event_not_over(e public.club_events, p_now timestamptz default now())
returns boolean
language sql
stable
set search_path = ''
as $$
  select e.event_date is distinct from (p_now at time zone 'America/Chicago')::date
      or (e.final_score is null
          and coalesce(
                e.end_at,
                (e.event_date + make_interval(mins => case when e.all_day then null
                                                           else private.start_minutes(e.start_time) end))
                  at time zone 'America/Chicago'
                  + case when e.team_ids is not null then interval '3 hours' else interval '2 hours' end,
                (e.event_date + 1)::timestamp at time zone 'America/Chicago') > p_now)
$$;

revoke execute on function private.event_not_over(public.club_events, timestamptz) from public;

-- 20261215003211_one_place_picture.sql's town_page; its `events` and each board's `next` leave out today's Events
-- that are over.
create or replace function public.town_page(p_town text, p_slug text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', p.id, 'name', p.name, 'kind', p.kind,
    -- Its own live photo first, by its registry id, as a Place's (business-accounts 08); else the page's own picture.
    'picture', coalesce(cover.url, p.picture),
    'picture_kind', case when cover.url is not null then 'photo' else p.picture_kind end,
    'picture_credit', case when cover.url is not null then cover.credit else p.picture_credit end,
    -- An Organizer's page (business-accounts 08): its logo from its registry entry, About and links as a Place's, and
    -- whether "Is this your page?" shows (nobody runs it yet).
    'organizer', p.organizer, 'about', p.about, 'links', p.links,
    -- Its mark when that is a logo (`private.page_picture`, the one rule; codebase-health-4 01).
    'logo', case when mark ->> 'kind' = 'logo' and mark ->> 'url' is not null
                 then jsonb_build_object('url', mark ->> 'url', 'hue', mark -> 'hue') end,
    'claimable', p.organizer and not exists (select 1 from public.place_claims c
                                             where c.kind = 'page' and c.target = p.id::text and c.state = 'linked'),
    -- The domain its email code goes to, for the proof step; null when it has no website of its own.
    'email_domain', case when p.organizer then private.claim_domain('page', p.id::text) end,
    'events', coalesce((
      with mine as (
        select array(
          select e.id
          from public.club_events e
          where lower(e.source_name) = lower(p.source_name) and e.status = 'approved' and e.cancelled_at is null
            and not e.followers_only and e.event_date >= (now() at time zone 'America/Chicago')::date
            and private.event_not_over(e)) as ids
      ),
      y as (
        select e.id, e.title, e.event_date, e.start_time, e.location
        from public.club_events e
        where e.id in (select s.id from mine m, private.events_shown_to(m.ids, now(), false) s(id))
        order by e.event_date, e.start_time
        limit 10
      )
      select jsonb_agg(x order by x ->> 'date', x ->> 'time')
      from (
        select jsonb_build_object('id', y.id, 'title', y.title, 'date', y.event_date, 'time', y.start_time,
                                  'location', y.location, 'recurrence', c.card ->> 'recurrence', 'card', c.card) as x
        -- The Event card, asked once for the list (inside-cards 27): the Event page's heart and the rest.
        from y left join private.event_cards(array(select y.id from y)) c on c.id = y.id
      ) z), '[]'::jsonb),
    'boards', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', b.id, 'name', b.name,
        'following', exists (select 1 from public.town_follows f where f.follower_id = auth.uid()
                             and f.target_type = 'board' and f.target_id = b.id),
        'next', (select jsonb_build_object('date', e.event_date, 'time', e.start_time)
                 from public.club_events e
                 where e.source_name = b.city_name and e.importance = 1 and e.status = 'approved'
                   and e.cancelled_at is null and e.event_date >= (now() at time zone 'America/Chicago')::date
                   and private.event_not_over(e)
                   and public.meeting_board(e) = b.id
                 order by e.event_date, e.start_time
                 limit 1)) order by b.name)
      from public.city_boards b
      where b.town = p.town and b.city_name = p.source_name), '[]'::jsonb))
  from public.town_pages p
  cross join lateral (select private.page_picture(p.id) as mark) mk
  left join lateral (select ph.url, ph.credit from public.place_photos ph
                     where ph.entry_id = p.entry_id and ph.status = 'live' and ph.kind = 'photo'
                     order by ph.position limit 1) cover on true
  where p.town = p_town and p.slug = p_slug
$$;

-- 20261125195811_importance_one_to_five.sql's board_meetings; today's meetings that are over are left out.
create or replace function public.board_meetings(p_board uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with y as (
    select e.id, e.title, e.event_date, e.start_time, e.location
    from public.city_boards b
    join public.club_events e on e.source_name = b.city_name and e.importance = 1
    where b.id = p_board and e.status = 'approved' and e.cancelled_at is null
      and e.event_date >= (now() at time zone 'America/Chicago')::date
      and private.event_not_over(e)
      and public.meeting_board(e) = b.id
    order by e.event_date, e.start_time
    limit 20
  )
  select coalesce(jsonb_agg(x order by x ->> 'date', x ->> 'time'), '[]'::jsonb)
  from (
    select jsonb_build_object('id', y.id, 'title', y.title, 'date', y.event_date, 'time', y.start_time,
                              'location', y.location, 'recurrence', c.card ->> 'recurrence', 'card', c.card) as x
    -- The Event card, asked once for the list (inside-cards 27): the Event page's heart and the rest.
    from y left join private.event_cards(array(select y.id from y)) c on c.id = y.id
  ) z
$$;
