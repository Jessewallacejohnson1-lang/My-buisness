-- Which writer wins on a listed Event (BP app docs/plans/codebase-health-3/issues/04). Waits for Jesse's yes.
--
-- 1. public.apply_judged (20261126225250_event_check_faults.sql's, copied whole), step 1 rewritten, and a call from a
--    morning script before this one refused (each Event the plan sends carries "plan": 2): the write plan
--    decides every fact of a listed Event (sources/scripts/writer_wins.py, its precedence table) and sends only what
--    changes; this writes it as given. Gone from here, now the plan's: the decline for a misread back to pending,
--    pending -> approved, the show-from day kept unless the date moved, the first category, cancelled_at = null on a
--    re-read (p_restored does it), a show's first day, an empty place or price or age kept, the About's four
--    branches, the cover's photo look, source_words' halves, followers_only, the activity. Kept: the constraints and
--    the unique key, the teams' rows, the mentions, News, the cancelled and restored lists, and the status check
--    against the row as it is when written (an admin's call made since the plan read it stands).
--    A listed Event is now written under its own key: another school's copy under one Bound id (game-card 19) made a
--    second row (15 live on 2026-11-29; they stay as they are).
-- 2. public.listed_for_writer (20261129143101_audit_event_fixes.sql's) also hands over what the plan decides from:
--    the About and its stamps, the host's words, the cover's look, who it's for, the businesses, the activity, the
--    game, and `judge_was`: each field the feed judge fixed, with the value it replaced (feed_judgments.was, the
--    earliest per field). A re-read that still says that value keeps the judge's fix.
--
-- No row changes when this is applied.
-- Roll back: re-run 20261126225250's apply_judged and 20261129143101's listed_for_writer, and the morning scripts from
-- before this ticket, together. Either half alone refuses the morning's save and writes nothing: the old scripts
-- send no "plan": 2, and the new scripts refuse a listed_for_writer with no About or stamps.

-- 1.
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
      place_entry_id text, sport text, team_ids text[], occasion text,
      followers_only boolean, activity_team text, activity_name text, price text, ages text, gender text, for_gender text,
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
      for_gender = case when l.item ? 'for_gender' then l.for_gender else e.for_gender end,
      collab_entry_ids = case when l.item ? 'collab_entry_ids' then l.collab_entry_ids else e.collab_entry_ids end,
      category = case when l.item ? 'category' then l.category else e.category end,
      shows_from = case when l.item ? 'shows_from' then l.shows_from else e.shows_from end,
      sport = case when l.item ? 'sport' then l.sport else e.sport end,
      team_ids = case when l.item ? 'team_ids' then l.team_ids else e.team_ids end,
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
      sport, team_ids, occasion, followers_only, activity_team, activity_name, price, ages, for_gender, collab_entry_ids,
      source_words)
    select x.status, 'event', x.title, x.event_date, x.start_time, x.end_at, x.all_day, x.location,
      x.description, x.source_name, x.source_url, x.source_uid, x.category, x.shows_from, x.place_entry_id,
      x.sport, x.team_ids, x.occasion, coalesce(x.followers_only, false), x.activity_team, x.activity_name,
      nullif(x.price, ''), nullif(x.ages, ''), nullif(x.gender, ''), coalesce(x.collab_entry_ids, '{}'),
      nullif(x.source_words, '')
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
      source_url text, tier numeric, status text, starts_at timestamptz, ends_on date, shows_from timestamptz, interests text[], place_entry_id text)
  ), judged as (
    select g.*,
      exists (select 1 from public.board_items b where lower(b.title) = lower(g.title) and b.source_name = g.source_name
              and coalesce(b.starts_at, '-infinity'::timestamptz) = coalesce(g.starts_at, '-infinity'::timestamptz)) as listed
    from given g
  ), written as (
    insert into public.board_items (title, blurb, category, source_name, source_url, tier, status,
      starts_at, ends_on, published_at, fetched_at, interests, place_entry_id)
    select x.title, x.blurb, x.category, x.source_name, x.source_url, x.tier, x.status, x.starts_at, x.ends_on,
      case when x.status = 'published' then greatest(now(), x.shows_from) end, now(), x.interests, x.place_entry_id
    from judged as x
    on conflict (lower(title), source_name, coalesce(starts_at, '-infinity'::timestamptz)) do update set
      blurb = excluded.blurb, source_url = excluded.source_url, fetched_at = now(),
      ends_on = coalesce(excluded.ends_on, board_items.ends_on),
      -- The first read's interests stand, as an Event's category does; a writer from before them
      -- (the cloud routine until this is pushed) leaves both as they were.
      interests = coalesce(board_items.interests, excluded.interests),
      place_entry_id = coalesce(excluded.place_entry_id, board_items.place_entry_id),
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

-- 2.
create or replace function public.listed_for_writer()
returns jsonb
language sql
stable
set search_path = ''
as $$
  select coalesce(jsonb_agg(to_jsonb(x)), '[]'::jsonb)
  from (
    select e.id, e.status, e.title, e.event_date, e.start_time, e.end_at, e.all_day, e.location,
           e.source_name, e.source_uid, e.source_url, e.price, e.category, e.shows_from, e.review_reason, e.cancelled_at,
           e.signups_closed_by, e.place_entry_id, e.description, e.about_written_at, e.source_words, e.photo_checked_at,
           e.ages, e.for_gender, e.collab_entry_ids, e.followers_only, e.activity_team, e.activity_name,
           e.sport, e.team_ids, e.occasion,
           coalesce((select jsonb_object_agg(w.k, w.v) from (
             select distinct on (f.k) f.k, f.v
             from public.feed_judgments j cross join lateral jsonb_each(j.was) as f(k, v)
             where j.event_id = e.id and j.outcome = 'fixed' order by f.k, j.judged_at) w), '{}'::jsonb) as judge_was,
           e.club_id is null and e.submitted_by is null as found,
           coalesce((select jsonb_agg(jsonb_build_object('source_name', m.source_name,
             'source_url', m.source_url, 'source_uid', m.source_uid, 'trust', m.trust, 'sure', m.sure))
             from public.event_mentions m where m.event_id = e.id), '[]'::jsonb) as mentions
    from public.club_events e
    where e.kind = 'event' and (e.event_date >= (now() at time zone 'America/Chicago')::date - 1
      or (e.end_at at time zone 'America/Chicago')::date >= (now() at time zone 'America/Chicago')::date)
      and (e.club_id is null
           or exists (select 1 from public.clubs c where c.id = e.club_id and c.status = 'approved' and not c.private))
  ) x;
$$;
