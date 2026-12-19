-- A Newsroom's News keeps the News card; a business's News with a photo draws as a post (BP app post-card 02; Jesse's
-- yes by name, 2026-12-15: "Yes to all three"). Adds only.
--
--   public.board_items     adds `newsroom boolean not null default false`: the News is a news outlet's or a public
--                          office's (city, county, state office, newspaper, radio, post office, utility). Schools,
--                          colleges and teams are not Newsrooms.
--   St. Joseph's Newsrooms  every News from City of St. Joseph, Stearns County, Newsleaders of St. Joseph and
--                          Sartell-St. Stephen (and Newsleaders), Minnesota Public Radio, Minnesota 511, Stearns
--                          Electric Association and Saint Joseph Post Office is marked.
--   private.news_photo     the photo read the Town feed, Following and Liked share (and the bell's News) now always
--                          answers one row: its poster says "newsroom": true for a Newsroom's News, with or without a
--                          photo; a business's says nothing (the app reads it as false). No photo and no mark: null,
--                          as before.
--   public.apply_judged    copies the writer's `newsroom` onto each News (sources/scripts/write_judged.py, from the
--                          registry's `newsroom: yes`). The copy of supabase/apply_judged.sql below.
--
-- Roll back: re-run private.news_photo from 20261118154501_news_carousel.sql and public.apply_judged from
-- 20261219030451_meets_every_school.sql, then `alter table public.board_items drop column newsroom`.

alter table public.board_items add column if not exists newsroom boolean not null default false;

update public.board_items set newsroom = true
where source_name in ('City of St. Joseph', 'Stearns County', 'Newsleaders of St. Joseph and Sartell-St. Stephen',
                      'Newsleaders', 'The Newsleaders', 'Minnesota Public Radio', 'Minnesota 511',
                      'Stearns Electric Association', 'Saint Joseph Post Office')
  and not newsroom;

create or replace function private.news_photo(p_news uuid)
returns table (url text, poster jsonb)
language sql
stable
security invoker
set search_path = public
as $$
  select q.url,
         nullif(coalesce(q.poster, '{}'::jsonb)
                || case when b.newsroom then '{"newsroom": true}'::jsonb else '{}'::jsonb end, '{}'::jsonb)
  from public.board_items b
  left join lateral (
    select q.url,
           jsonb_build_object('aspect', q.width::float8 / nullif(q.height, 0))
           || case when q.whole then '{"flyer": true}'::jsonb else '{}'::jsonb end
           || coalesce((select jsonb_build_object('photos', jsonb_agg(r.url order by r.position, r.id))
                          from (select r.url, r.position, r.id
                                  from public.place_photos r
                                 where r.news_id = p_news and r.status = 'live' and r.kind = 'news'
                                 order by r.position, r.id
                                 limit 10) r
                        having count(*) > 1), '{}'::jsonb) as poster
    from public.place_photos q
    where q.news_id = p_news and q.status = 'live' and q.kind = 'news'
    order by q.position, q.id
    limit 1
  ) q on true
  where b.id = p_news;
$$;
revoke execute on function private.news_photo(uuid) from public;
grant execute on function private.news_photo(uuid) to anon, authenticated;

create or replace function public.apply_judged(p_events jsonb, p_mentions jsonb, p_upgrades jsonb, p_news jsonb,
                                    p_cancelled jsonb default '[]', p_restored jsonb default '[]')
returns jsonb
language plpgsql
set search_path = ''
as $$
declare
  n_events int; n_mentions int; n_upgrades int; n_news int; n_cancelled int; n_restored int;
  events_added jsonb; news_added jsonb;
begin
  -- The plan that decides (sources/scripts/writer_wins.py) marks each Event it sends "plan": 2. A morning script from
  -- before it sent a listed Event whole, for this step to judge; written as given, that would undo every rule above, so
  -- a call with one such Event is refused whole. Either go-live order is safe, and so is rolling back the scripts alone.
  if exists (select 1 from jsonb_array_elements(p_events) as x(item) where x.item->>'plan' is distinct from '2') then
    raise exception 'apply_judged: an Event without "plan": 2 comes from a morning script before codebase-health-3 04; nothing written';
  end if;

  -- 0. Every team a game names (game-card 01), so its card has both before a logo is found.
  insert into public.teams (id, name, short_name)
  select distinct t.id, t.name, coalesce(t.short, t.name)
  from jsonb_to_recordset(p_events) as x(team_ids text[], team_names text[], team_shorts text[])
  cross join lateral unnest(x.team_ids, x.team_names, x.team_shorts) as t(id, name, short)
  where t.id is not null and t.name is not null
  on conflict (id) do nothing;

  -- 1. Events as the plan sent them (write_judged.payloads; writer_wins decides which writer wins on each fact). One
  --    already listed under its key takes each column the plan sent, as given, and keeps every column it left out; a
  --    new one is added whole. Under a key that came meanwhile, the row is left as it is: the plan never saw it.
  --    Added are the ones inserted.
  with given as (
    select a.n, a.item, x.*
    from jsonb_array_elements(p_events) with ordinality as a(item, n)
    cross join lateral jsonb_to_record(a.item) as x(status text, title text, event_date date,
      start_time text, end_at timestamptz, all_day boolean, location text, description text,
      source_name text, source_url text, source_uid text, category text, shows_from date,
      place_entry_id text, sport text, team_ids text[], meet_teams text[], occasion text,
      followers_only boolean, activity_team text, activity_name text, price text, ages text, signup_by date, gender text, for_gender text,
      collab_entry_ids text[], source_words text, about_written_at timestamptz, photo_checked_at timestamptz)
  ), listed as (
    select g.*, e.id as event_id
    from given g join public.club_events e on e.source_name = g.source_name and e.source_uid = g.source_uid
  ), changed as (
    update public.club_events e set
      -- The status the plan sent, against the row as it is now (as p_upgrades does): an admin's call made since the
      -- plan read it stands. Only pending -> approved, and a misread's decline back to pending.
      status = case when not l.item ? 'status' then e.status
        when l.status = 'approved' and e.status = 'pending' and e.review_reason is null then 'approved'
        when l.status = 'pending' and e.status = 'rejected' and e.review_reason is not null
          and e.review_reason <> 'not_event' then 'pending'
        else e.status end,
      title = case when l.item ? 'title' then l.title else e.title end,
      event_date = case when l.item ? 'event_date' then l.event_date else e.event_date end,
      start_time = case when l.item ? 'start_time' then l.start_time else e.start_time end,
      end_at = case when l.item ? 'end_at' then l.end_at else e.end_at end,
      all_day = case when l.item ? 'all_day' then l.all_day else e.all_day end,
      location = case when l.item ? 'location' then l.location else e.location end,
      place_entry_id = case when l.item ? 'place_entry_id' then l.place_entry_id else e.place_entry_id end,
      description = case when l.item ? 'description' then l.description else e.description end,
      about_written_at = case when l.item ? 'about_written_at' then l.about_written_at else e.about_written_at end,
      source_words = case when l.item ? 'source_words' then l.source_words else e.source_words end,
      photo_checked_at = case when l.item ? 'photo_checked_at' then l.photo_checked_at else e.photo_checked_at end,
      source_url = case when l.item ? 'source_url' then l.source_url else e.source_url end,
      price = case when l.item ? 'price' then l.price else e.price end,
      ages = case when l.item ? 'ages' then l.ages else e.ages end,
      signup_by = case when l.item ? 'signup_by' then l.signup_by else e.signup_by end,
      for_gender = case when l.item ? 'for_gender' then l.for_gender else e.for_gender end,
      collab_entry_ids = case when l.item ? 'collab_entry_ids' then l.collab_entry_ids else e.collab_entry_ids end,
      category = case when l.item ? 'category' then l.category else e.category end,
      shows_from = case when l.item ? 'shows_from' then l.shows_from else e.shows_from end,
      sport = case when l.item ? 'sport' then l.sport else e.sport end,
      team_ids = case when l.item ? 'team_ids' then l.team_ids else e.team_ids end,
      meet_teams = case when l.item ? 'meet_teams' then l.meet_teams else e.meet_teams end,
      occasion = case when l.item ? 'occasion' then l.occasion else e.occasion end,
      followers_only = case when l.item ? 'followers_only' then l.followers_only else e.followers_only end,
      activity_team = case when l.item ? 'activity_team' then l.activity_team else e.activity_team end,
      activity_name = case when l.item ? 'activity_name' then l.activity_name else e.activity_name end
    from listed l
    where e.id = l.event_id
    returning 1
  ), added as (
    insert into public.club_events (status, kind, title, event_date, start_time, end_at, all_day,
      location, description, source_name, source_url, source_uid, category, shows_from, place_entry_id,
      sport, team_ids, meet_teams, occasion, followers_only, activity_team, activity_name, price, ages, for_gender, collab_entry_ids,
      source_words, signup_by)
    select x.status, 'event', x.title, x.event_date, x.start_time, x.end_at, x.all_day, x.location,
      x.description, x.source_name, x.source_url, x.source_uid, x.category, x.shows_from, x.place_entry_id,
      x.sport, x.team_ids, x.meet_teams, x.occasion, coalesce(x.followers_only, false), x.activity_team, x.activity_name,
      nullif(x.price, ''), nullif(x.ages, ''), nullif(x.gender, ''), coalesce(x.collab_entry_ids, '{}'),
      nullif(x.source_words, ''), x.signup_by
    from given as x
    where not exists (select 1 from listed l where l.n = x.n)
    on conflict on constraint club_events_source_uid_key do nothing
    returning source_name, source_uid
  )
  select (select count(*) from changed) + (select count(*) from added),
    coalesce((select jsonb_agg(g.n - 1 order by g.n) from given g
              where exists (select 1 from added a where a.source_name = g.source_name and a.source_uid = g.source_uid)), '[]')
  into n_events, events_added;

  -- 2. Every mention (ADR-021), counted toward the two-mention rule next time.
  insert into public.event_mentions (event_id, source_name, source_url, source_uid, trust, sure)
  select e.id, x.source_name, x.source_url, x.source_uid, x.trust, x.sure
  from jsonb_to_recordset(p_mentions) as x(event_id uuid, event_source_name text,
    event_source_uid text, source_name text, source_url text, source_uid text, trust text, sure boolean)
  join public.club_events e on e.id = x.event_id
    or (x.event_id is null and e.source_name = x.event_source_name and e.source_uid = x.event_source_uid)
  on conflict (event_id, source_name, source_url) do update set source_uid = excluded.source_uid,
    trust = excluded.trust, sure = excluded.sure, last_seen = now();
  get diagnostics n_mentions = row_count;

  -- 3. Listed events a new mention publishes: pending -> approved, never an admin's call.
  update public.club_events e set status = 'approved'
  from jsonb_array_elements_text(p_upgrades) as x(id)
  where e.id = x.id::uuid and e.status = 'pending' and e.review_reason is null
    and e.club_id is null and e.submitted_by is null;
  get diagnostics n_upgrades = row_count;

  -- 4. News for the town board's store, with its publish time, its interests and the place that
  --    posted it (town-feed 35). The plan left repeats out (write_judged.repeat_of); each is added, or
  --    re-read into the one already there under the same title.
  with given as (
    select a.n, x.*
    from jsonb_array_elements(p_news) with ordinality as a(item, n)
    cross join lateral jsonb_to_record(a.item) as x(title text, blurb text, category text, source_name text,
      source_url text, tier numeric, status text, starts_at timestamptz, ends_on date, shows_from timestamptz, interests text[], place_entry_id text,
      newsroom boolean)
  ), judged as (
    select g.*,
      exists (select 1 from public.board_items b where lower(b.title) = lower(g.title) and b.source_name = g.source_name
              and coalesce(b.starts_at, '-infinity'::timestamptz) = coalesce(g.starts_at, '-infinity'::timestamptz)) as listed
    from given g
  ), written as (
    insert into public.board_items (title, blurb, category, source_name, source_url, tier, status,
      starts_at, ends_on, published_at, fetched_at, interests, place_entry_id, newsroom)
    select x.title, x.blurb, x.category, x.source_name, x.source_url, x.tier, x.status, x.starts_at, x.ends_on,
      case when x.status = 'published' then greatest(now(), x.shows_from) end, now(), x.interests, x.place_entry_id,
      -- A Newsroom's News (BP app post-card 02): the registry's `newsroom: yes`, which the writer copies on.
      coalesce(x.newsroom, false)
    from judged as x
    on conflict (lower(title), source_name, coalesce(starts_at, '-infinity'::timestamptz)) do update set
      blurb = excluded.blurb, source_url = excluded.source_url, fetched_at = now(),
      ends_on = coalesce(excluded.ends_on, board_items.ends_on),
      -- The first read's interests stand, as an Event's category does; a writer from before them
      -- (the cloud routine until this is pushed) leaves both as they were.
      interests = coalesce(board_items.interests, excluded.interests),
      place_entry_id = coalesce(excluded.place_entry_id, board_items.place_entry_id),
      newsroom = board_items.newsroom or excluded.newsroom,
      status = case when board_items.status = 'staging' and excluded.status = 'published'
        then 'published' else board_items.status end,
      published_at = case when board_items.status = 'staging' and excluded.status = 'published'
        then excluded.published_at else board_items.published_at end
    returning 1
  )
  select (select count(*) from written),
    coalesce(jsonb_agg(n - 1 order by n) filter (where not listed), '[]')
  into n_news, news_added
  from judged;

  -- 5. Found events their schedule dropped: kept and marked cancelled, never deleted; the app
  --    shows the Canceled tag (Jesse, 2026-10-15), so the title stays as written.
  update public.club_events e set cancelled_at = now()
  from jsonb_array_elements_text(p_cancelled) as x(id)
  where e.id = x.id::uuid and e.cancelled_at is null and e.club_id is null and e.submitted_by is null;
  get diagnostics n_cancelled = row_count;

  -- 6. Cancelled events back on their schedule: a re-read by its own source or a mention under another's (the plan
  --    lists both).
  update public.club_events e set cancelled_at = null
  from jsonb_array_elements_text(p_restored) as x(id)
  where e.id = x.id::uuid and e.cancelled_at is not null;
  get diagnostics n_restored = row_count;

  return jsonb_build_object('events', n_events, 'mentions', n_mentions,
                            'published_by_mention', n_upgrades, 'news', n_news,
                            'cancelled', n_cancelled, 'restored', n_restored,
                            'added', jsonb_build_object('events', events_added, 'news', news_added));
end;
$$;

revoke all on function public.apply_judged(jsonb, jsonb, jsonb, jsonb, jsonb, jsonb) from public, anon, authenticated;
grant execute on function public.apply_judged(jsonb, jsonb, jsonb, jsonb, jsonb, jsonb) to service_role;
