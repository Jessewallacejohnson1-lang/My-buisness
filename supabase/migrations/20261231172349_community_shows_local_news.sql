-- Community shows every local news story (BP app friends 34; Jesse, 2026-12-31: "I want it to show like all the new news
-- stories", then "yes" to the live database change by name). A News can now be up on the Friends tab's Community tab alone:
-- board_items.status 'community', beside 'published' (everywhere). Every read that asks for `status = 'published'` (the
-- Town feed, its later read, Following, a Newsroom's page, tags, deals) leaves it out as it is.
--
--   public.board_items       status takes 'community'; the app may read such a row, and comment on it.
--   private.news_cards, comment_readers, claim_comment, report_comment, feed_judge
--                            take 'community' as they take 'published'.
--   private.is_school_closing   new: whether a News is a school closing the weather function wrote.
--   public.get_community_stories   the Community stories as before (90 days), and now the Newsrooms' News, Community-only
--                            News and school closings, each until News's own day to leave; newest first by the time its card
--                            says. A game story stays with its teams' followers.
--   public.apply_judged      writes 'community' as the writer sends it.
--   This week's Area news that waited unseen under level 4 goes to Community, from the day it was found.
-- Adds only: no column or row goes. Rolls back: set the 'community' rows to 'staging', then the check and the read rule as
-- 20261030202348_quick_locks.sql has it, the comment rules and functions from 20261219014758_news_comments.sql, news_cards
-- from 20261230152212_ads_stay_30_days.sql, feed_judge from 20261225202040_place_events_stay.sql, get_community_stories
-- from 20261221072401_community_stories.sql and apply_judged from 20261222200011_area_news_game_stories.sql.

alter table public.board_items drop constraint board_items_status_check;
alter table public.board_items add constraint board_items_status_check
  check (status in ('staging', 'published', 'community', 'archived'));

alter policy "read published items" on public.board_items using (status in ('published', 'community'));

alter policy "read comments" on public.event_comments
  using (event_comments.user_id = (select auth.uid())
         or (event_comments.status = 'shown' and private.shows_poster(event_comments.user_id)
             and (exists (select 1 from public.club_events e
                          where e.id = event_comments.event_id and e.kind = 'post'
                            and private.shows_poster(e.submitted_by))
                  or exists (select 1 from public.board_items b
                             where b.id = event_comments.news_id and b.status in ('published', 'community')))));

alter policy "own comments insert" on public.event_comments
  with check (event_comments.user_id = (select auth.uid()) and event_comments.status = 'pending'
              and event_comments.checked_at is null
              and (exists (select 1 from public.club_events e
                           where e.id = event_comments.event_id and e.kind = 'post' and e.status = 'approved'
                             and private.shows_poster(e.submitted_by))
                   or exists (select 1 from public.board_items b
                              where b.id = event_comments.news_id and b.status in ('published', 'community')
                                and b.category in ('business', 'announcement', 'campus', 'school', 'road'))));

create or replace function private.news_cards(p_news uuid[], p_now timestamptz)
returns table (id uuid, title text, blurb text, category text, source_name text, source_url text, place_entry_id text,
               importance smallint, must_know boolean, interests text[], shows_at timestamptz, leaves_at timestamptz,
               image_url text, poster jsonb, place_picture jsonb, heart_count int, hearted boolean, published_at timestamptz)
language sql
stable
security invoker
set search_path = ''
as $$
  select b.id, b.title, b.blurb, b.category, b.source_name, b.source_url, b.place_entry_id, b.importance, b.must_know,
         b.interests, a.shows_at, l.leaves_at, np.url, np.poster, private.entry_picture(b.place_entry_id),
         private.news_heart_count(b.id),
         exists (select 1 from public.news_likes h where h.item_id = b.id and h.user_id = auth.uid()),
         b.published_at
  from public.board_items b
  cross join lateral (
    select case when b.published_at > b.created_at + interval '1 hour' then b.published_at
                else least(b.posted_at, b.published_at) end as shows_at
  ) a
  cross join lateral (
    select case when d.last_day is not null
                then least(a.shows_at + interval '30 days', (d.last_day + 1)::timestamp at time zone 'America/Chicago')
                -- An ad that is true on any day, as private.town_feed calls one.
                when b.importance = 1 and b.category = 'business' and b.starts_at is null and b.team_ids is null
                then a.shows_at + interval '30 days'
                else a.shows_at + interval '7 days' end as leaves_at
    from (select coalesce(b.ends_on,
                          case when (b.starts_at at time zone 'America/Chicago')::date >= (b.published_at at time zone 'America/Chicago')::date
                               then (b.starts_at at time zone 'America/Chicago')::date end) as last_day) d
  ) l
  left join lateral private.news_photo(b.id) np on true
  where b.id = any (p_news)
    -- Each caller that must not show a Community-only story picks its rows by `status = 'published'` itself.
    and b.status in ('published', 'community')
    and b.category in ('business', 'announcement', 'campus', 'school', 'road')
    and nullif(btrim(b.source_url), '') is not null
    and b.published_at <= p_now
    and l.leaves_at > p_now
$$;

create or replace function private.comment_readers(p_comment uuid, p_people uuid[])
returns uuid[]
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(array_agg(distinct r), '{}')
  from unnest(p_people) r
  join public.event_comments c on c.id = p_comment
  left join public.club_events e on e.id = c.event_id
  left join public.board_items b on b.id = c.news_id
  where r is not null and r <> c.user_id
    and not private.blocked_between(r, c.user_id)
    and ((e.kind = 'post' and e.status = 'approved'
          and not private.blocked_between(r, e.submitted_by)
          and (not e.friends_only or r = e.submitted_by
               or exists (select 1 from private.friendships f
                          where f.a = least(r, e.submitted_by) and f.b = greatest(r, e.submitted_by)))
          and (e.club_id is null or r = e.submitted_by
               or exists (select 1 from public.clubs g where g.id = e.club_id and g.status = 'approved' and not g.private)
               or exists (select 1 from public.club_members j where j.club_id = e.club_id and j.user_id = r))
          and not exists (select 1 from public.feed_mutes m
                          where m.user_id = r and m.host in (c.user_id::text, coalesce(e.as_place, e.as_page::text, e.submitted_by::text)))
          and not exists (select 1 from public.feed_actions a
                          where a.user_id = r and a.item_id = e.id and a.action in ('not_interested', 'reported')))
         or (b.status in ('published', 'community')
             and not exists (select 1 from public.feed_mutes m
                             where m.user_id = r and m.host in (c.user_id::text, b.source_name))
             and not exists (select 1 from public.news_hides h where h.user_id = r and h.item_id = b.id)))
$$;

create or replace function public.claim_comment(p_comment uuid, p_user uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_claimed boolean;
begin
  perform pg_advisory_xact_lock(hashtextextended('claim_comment:' || p_user::text, 0));
  if (select count(*) from private.comment_checks
      where user_id = p_user and at > now() - interval '24 hours') >= 50 then
    return 'limit';
  end if;
  with c as (
    update public.event_comments c
    set checked_at = now(),
        created_at = now(),
        at_names = private.comment_at_names(p_user, coalesce(c.event_id, c.news_id), c.body, c.at_names)
    where c.id = p_comment and c.user_id = p_user and c.status = 'pending' and c.checked_at is null
      and (exists (select 1 from public.club_events e
                   where e.id = c.event_id and e.kind = 'post' and e.status = 'approved'
                     and not private.blocked_between(p_user, e.submitted_by)
                     and (not e.friends_only or e.submitted_by = p_user
                          or exists (select 1 from private.friendships f
                                     where f.a = least(p_user, e.submitted_by) and f.b = greatest(p_user, e.submitted_by))))
           or exists (select 1 from public.board_items b where b.id = c.news_id and b.status in ('published', 'community')))
    returning 1
  )
  select exists (select 1 from c) into v_claimed;
  if not v_claimed then
    return 'no';
  end if;
  insert into private.comment_checks (user_id) values (p_user);
  return 'claimed';
end
$$;

create or replace function public.report_comment(p_comment uuid, p_reason text)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
  v public.event_comments;
  v_words text;
begin
  select c.* into v from public.event_comments c
  left join public.club_events e on e.id = c.event_id
  left join public.board_items b on b.id = c.news_id
  where c.id = p_comment and c.user_id <> me and c.status = 'shown' and private.shows_poster(c.user_id)
    and ((e.status = 'approved' and private.shows_poster(e.submitted_by)
          and (not e.friends_only or private.sees_post(e.submitted_by)))
         or b.status in ('published', 'community'));
  if v.id is null then
    raise exception 'comment_not_seen' using errcode = '42501';
  end if;
  v_words := coalesce((select e.title from public.club_events e where e.id = v.event_id),
                      (select b.title from public.board_items b where b.id = v.news_id));
  insert into private.comment_reports (comment_id, writer_name, body, post_words, reason)
  select v.id, (select btrim(p.display_name) from public.town_profiles p where p.user_id = v.user_id),
         v.body, v_words, p_reason;
end;
$$;

create or replace function public.feed_judge(p_row jsonb)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  r jsonb := p_row;
  fix jsonb := coalesce(p_row->'fix', '{}');
  e public.club_events;
  n public.board_items;
  followed boolean;
  done text := p_row->>'outcome';
  before jsonb;
begin
  if r ? 'event_id' then
    select * into e from public.club_events where id = (r->>'event_id')::uuid for update;
    if not found then return 'gone'; end if;
    followed := exists (select 1 from public.event_rsvps x where x.event_id = e.id)
             or exists (select 1 from public.event_likes x where x.event_id = e.id);
    if done in ('fixed', 'taken out') and (e.status <> 'approved' or e.kind is distinct from 'event' or e.submitted_by is not null
        -- A Place's own Event kept after its Owner left has no author, and is still not a found one (break-it 31).
        or e.as_place is not null or e.as_page is not null
        or e.club_id is not null or e.cancelled_at is not null
        -- A game is its schedule's, but for a start or place its tournament's own page gives (sources/scripts/tournaments.py).
        or (e.sport is not null and not (done = 'fixed' and r->>'read_as' = 'tournament page'
            and not exists (select 1 from jsonb_object_keys(fix) k
                            where k not in ('start_time', 'end_at', 'location', 'place_entry_id', 'moved_at'))))) then
      done := 'left';
    elsif done = 'taken out' and followed then
      done := 'left';
    elsif done = 'taken out' then
      before := jsonb_build_object('status', e.status);
      update public.club_events set status = 'rejected', review_reason = r->>'reason' where id = e.id;
    elsif done = 'fixed' then
      select jsonb_object_agg(k, to_jsonb(e)->k) into before
      from (select jsonb_object_keys(fix) union select 'moved_from' where fix ? 'moved_at') x(k) where to_jsonb(e) ? k;
      update public.club_events set
        title = coalesce(nullif(fix->>'title', ''), title),
        event_date = coalesce((fix->>'event_date')::date, event_date),
        start_time = case when fix ? 'start_time' then fix->>'start_time' else start_time end,
        all_day = case when fix ? 'start_time' then fix->>'start_time' is null else all_day end,
        end_at = case when fix ? 'end_at' then (fix->>'end_at')::timestamptz else end_at end,
        location = coalesce(nullif(fix->>'location', ''), location),
        place_entry_id = case when fix ? 'location' then fix->>'place_entry_id' else place_entry_id end,
        -- The next morning's map spots find the new place's.
        lat = case when fix ? 'location' then null else lat end,
        lng = case when fix ? 'location' then null else lng end,
        spot_looked_at = case when fix ? 'location' then null else spot_looked_at end,
        description = coalesce(nullif(fix->>'description', ''), description),
        about_written_at = case when fix ? 'description' then now() else about_written_at end,
        price = case when fix ? 'price' then nullif(fix->>'price', '') else price end,
        ages = case when fix ? 'ages' then nullif(fix->>'ages', '') else ages end
      where id = e.id;
      if not followed or fix ? 'moved_at' then
        update public.club_events set
          moved_at = case when fix ? 'moved_at' then null else e.moved_at end,
          moved_from = case when fix ? 'moved_at' then null else e.moved_from end
        where id = e.id;
      end if;
    end if;

  elsif r ? 'news_id' then
    select * into n from public.board_items where id = (r->>'news_id')::uuid for update;
    if not found then return 'gone'; end if;
    if done in ('fixed', 'taken out') and n.status not in ('published', 'community') then
      done := 'left';
    elsif done = 'taken out' and exists (select 1 from public.news_likes x where x.item_id = n.id) then
      done := 'left';
    elsif done = 'taken out' then
      before := jsonb_build_object('status', n.status);
      update public.board_items set status = 'archived' where id = n.id;
    elsif done = 'fixed' then
      select jsonb_object_agg(k, to_jsonb(n)->k) into before
      from jsonb_object_keys(fix) k where to_jsonb(n) ? k;
      update public.board_items set
        title = coalesce(nullif(fix->>'title', ''), title),
        blurb = coalesce(nullif(fix->>'blurb', ''), blurb),
        ends_on = case when fix ? 'ends_on' then (fix->>'ends_on')::date else ends_on end
      where id = n.id;
    end if;
  end if;

  insert into public.feed_judgments (event_id, news_id, title, read_as, outcome, why, was)
  values ((r->>'event_id')::uuid, (r->>'news_id')::uuid, r->>'title', r->>'read_as', done, left(r->>'why', 600), before);
  return done;
end;
$$;

-- private.school_closings is the server's own; the read below runs as its caller.
create or replace function private.is_school_closing(p_item uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from private.school_closings s where s.news_id = p_item)
$$;
revoke execute on function private.is_school_closing(uuid) from public;
grant execute on function private.is_school_closing(uuid) to anon, authenticated;

create or replace function public.get_community_stories(p_now timestamptz default now())
returns table (news jsonb)
language sql
stable
security invoker
set search_path = public
as $$
  with me as (
    select p.birthday is null or p.birthday <= (p_now at time zone 'America/Chicago')::date - interval '18 years' as adult
    from (select 1) one
    left join public.town_profiles p on p.user_id = auth.uid()
  ),
  cards as (
    -- A Community story, 90 days: its card is asked for as of the moment it was published, when news_cards still kept it.
    select n.*, n.published_at + interval '90 days' as stays
    from public.community_stories s
    join public.board_items b on b.id = s.news_id
    cross join lateral private.news_cards(array[b.id], b.published_at) n
    where b.published_at > p_now - interval '90 days'
    union all
    -- Local news: a Newsroom's, Community-only, or a school closing, until News's own day to leave.
    select n.*, n.leaves_at
    from private.news_cards(array(
      select b.id from public.board_items b
      where b.status in ('published', 'community') and b.team_ids is null
        and b.published_at > p_now - interval '30 days' and b.published_at <= p_now
        and (b.newsroom or b.status = 'community' or b.category = 'school' and private.is_school_closing(b.id))
        and not exists (select 1 from public.community_stories s where s.news_id = b.id)), p_now) n
  )
  select jsonb_build_object(
           'id', n.id, 'title', n.title, 'image_url', n.image_url, 'source_name', n.source_name,
           'created_at', n.shows_at, 'leaves_at', n.stays,
           'place_picture', n.place_picture, 'description', n.blurb,
           'kind', 'news'::text, 'source_url', n.source_url,
           'poster', nullif(coalesce(n.poster, '{}'::jsonb)
                            || jsonb_strip_nulls(jsonb_build_object('comments', nullif(private.comment_count(n.id), 0))),
                            '{}'::jsonb),
           'heart_count', n.heart_count, 'hearted', n.hearted)
  from cards n
  cross join me
  where not exists (select 1 from public.feed_mutes m where m.user_id = auth.uid() and m.host = n.source_name)
    and not exists (select 1 from public.news_hides h where h.user_id = auth.uid() and h.item_id = n.id)
    and (me.adult or not private.adults_only(n.place_entry_id, null, n.title || ' ' || coalesce(n.blurb, '')))
  order by n.shows_at desc, n.id
$$;

-- As supabase/apply_judged.sql.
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
      newsroom boolean, town text, team_ids text[])
  ), judged as (
    select g.*,
      exists (select 1 from public.board_items b where lower(b.title) = lower(g.title) and b.source_name = g.source_name
              and coalesce(b.starts_at, '-infinity'::timestamptz) = coalesce(g.starts_at, '-infinity'::timestamptz)) as listed
    from given g
  ), written as (
    insert into public.board_items (title, blurb, category, source_name, source_url, tier, status,
      starts_at, ends_on, published_at, fetched_at, interests, place_entry_id, newsroom, town, team_ids)
    select x.title, x.blurb, x.category, x.source_name, x.source_url, x.tier, x.status, x.starts_at, x.ends_on,
      case when x.status in ('published', 'community') then greatest(now(), x.shows_from) end, now(), x.interests, x.place_entry_id,
      -- A Newsroom's News (BP app post-card 02): the registry's `newsroom: yes`, which the writer copies on.
      coalesce(x.newsroom, false),
      -- Area news (BP app area-news 02): the town or area an outlet's story happened in, null for the Town's own. The
      -- writer sends it `staging`, unseen, and importance.py publishes it at level 4 or 5, or gives it to Community
      -- alone (`community`, BP app friends 34); local politics comes `community` from the writer.
      x.town,
      -- An outlet's game story (BP app area-news 05): the teams with a page it names; the writer sends it published and
      -- the Town feed shows it to their followers at any level.
      x.team_ids
    from judged as x
    on conflict (lower(title), source_name, coalesce(starts_at, '-infinity'::timestamptz)) do update set
      blurb = excluded.blurb, source_url = excluded.source_url, fetched_at = now(),
      ends_on = coalesce(excluded.ends_on, board_items.ends_on),
      -- The first read's interests stand, as an Event's category does; a writer from before them
      -- (the cloud routine until this is pushed) leaves both as they were.
      interests = coalesce(board_items.interests, excluded.interests),
      place_entry_id = coalesce(excluded.place_entry_id, board_items.place_entry_id),
      newsroom = board_items.newsroom or excluded.newsroom,
      town = coalesce(board_items.town, excluded.town),
      team_ids = coalesce(board_items.team_ids, excluded.team_ids),
      status = case when board_items.status = 'staging' and excluded.status in ('published', 'community')
          or board_items.status = 'community' and excluded.status = 'published'
        then excluded.status else board_items.status end,
      published_at = case when board_items.status = 'staging' and excluded.status in ('published', 'community')
          or board_items.status = 'community' and excluded.status = 'published'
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

-- This week's waiting stories, by name (34 waited; 22 go up, each from the day it was found, so each leaves on its own
-- seventh day). Left out: three game stories, a snow story whose weather has passed, and those past their week.
update public.board_items set status = 'community', published_at = created_at
where status = 'staging' and id in (
  'fc62ab3b-6bd4-41e6-8c79-0aa32ce0b707', '184e7f26-dfb2-466a-8a8c-a227c41b33f6', '1226ad3c-5b14-4d02-ac53-a15938b699aa',
  '33c97684-294a-45a6-a4e7-b9838a1dab5e', '0395613b-4069-4d16-86bc-e557d78b315f', 'c9701fa6-5ba9-4044-af17-de2b74a8bfeb',
  '98e9e73b-7dc0-4080-a9de-370e9b29a050', 'd7987c73-2832-4e71-9e31-927da2d1bad3', 'f91d4c8f-fc64-4c68-b4e2-2b6bb6e998e6',
  '8599c391-c69a-4959-b7d2-05fb24374a30', '3b5b10c4-c9e7-4ce0-99d8-659b7e107b14', '4e03908a-5b3c-4929-8ccb-c5003571b8bb',
  '7be589d5-86a7-4133-bfa3-238c780fb206', '0041f14e-60f3-4f7f-8baf-c104c1ae466a', 'ea4e7ac9-6073-4980-9fb6-140beaf4c1e4',
  '09e51237-eafd-48b4-91f9-df88cdb63d63', '03e193fb-75d5-4e8c-9d6f-fade62f8189a', '5f901624-004b-4158-bb32-c079cf35aad4',
  'a243147c-9b21-4afc-bcfc-8f1a8335fa74', '46552d53-16b8-4708-abb2-17a2202a35b6', 'd737b0dc-0f73-4e43-b33a-fab750096bc1',
  'd82b6ea2-07f2-4501-af09-b4b40bb7de94');

-- One named its highway study by the story's other half (WJON, 2026-12-29: 13 sites for apartments).
update public.board_items set title = 'Highway 10 could become a freeway',
  blurb = 'East St. Cloud could lose some stoplights. The study ends in early 2027.'
where id = 'd7987c73-2832-4e71-9e31-927da2d1bad3' and title = 'Highway 10 and 15 study';
