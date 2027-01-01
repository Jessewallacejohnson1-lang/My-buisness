-- A live warning sits on top of Community until it ends (BP app friends 35; Jesse, 2026-12-31: "yes" to build and push,
-- by name to "a way for the app to read live warnings", told "These changes add things and delete nothing").
--
-- A warning is a News row, as a school closing is, so its heart, comments, share and page work with no new table. The
-- weather function reads the Weather Service's alerts for the town's zone every 15 minutes and sends the ones on now
-- here (public.save_warnings): one row per event name, changed in place while it stays on (its id, hearts and comments
-- stay), ended (ends_at = now) once it is gone from the list. Community shows it only until it ends, the end checked in
-- the read, so a warning leaves even while the weather read is failing.
--
--   public.board_items       ends_at (null on every other News) and the category 'warning'. It goes up with status
--                            'community', so every read that asks for 'published' (the Town feed, Following, Big News,
--                            a Newsroom's page, Search) leaves it out, and every read that lists its categories too.
--   private.warnings         which row is each event's while it is on.
--   public.save_warnings     the server's alone: the alerts on now, whole.
--   private.news_cards       takes 'warning'; a warning leaves at its end, else 30 minutes after the last read that saw it.
--   public.get_community_stories   warnings first, the soonest to end first, each with a "warning" key ({area, ends_at})
--                            beside the keys every News has. Its kind stays "news", so an app from before this draws it as
--                            a News card.
--   "own comments insert"    takes 'warning'.
-- Adds only: no column or row goes. Rolls back: news_cards, get_community_stories and the comment rule from
-- 20261231172349_community_shows_local_news.sql; drop save_warnings and private.warnings; the column and the category can
-- stay.

alter table public.board_items add column ends_at timestamptz;
comment on column public.board_items.ends_at is
  'A warning''s end as the Weather Service gives it (BP app friends 35), or when it left the list; null on other News.';

alter table public.board_items drop constraint board_items_category_check;
alter table public.board_items add constraint board_items_category_check
  check (category in ('event', 'announcement', 'road', 'school', 'campus', 'business', 'warning'));

create table private.warnings (
  town text not null,
  event text not null,
  news_id uuid not null references public.board_items (id) on delete cascade,
  primary key (town, event)
);

-- p_alerts: every alert on now for the town, one per event name, each {event, title, words, ends, area, url}. An event
-- no longer in it ends now; one still in it is written over in place; a new one is a new row.
create function public.save_warnings(p_town text, p_alerts jsonb, p_now timestamptz default now())
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  a jsonb;
  v_id uuid;
  n_new int := 0;
  n_on int := 0;
  n_off int;
begin
  with gone as (
    delete from private.warnings w
    where w.town = p_town and not exists (select 1 from jsonb_array_elements(p_alerts) x where x ->> 'event' = w.event)
    returning w.news_id
  )
  update public.board_items b set ends_at = least(coalesce(b.ends_at, p_now), p_now)
  from gone where b.id = gone.news_id;
  get diagnostics n_off = row_count;

  for a in select * from jsonb_array_elements(p_alerts) loop
    v_id := (select w.news_id from private.warnings w where w.town = p_town and w.event = a ->> 'event');
    if v_id is null then
      insert into public.board_items (title, blurb, category, source_name, source_url, tier, status, starts_at, ends_at,
                                      published_at, fetched_at, town)
      values (a ->> 'title', nullif(a ->> 'words', ''), 'warning', 'National Weather Service', a ->> 'url', 1, 'community',
              p_now, (a ->> 'ends')::timestamptz, p_now, p_now, a ->> 'area')
      -- The same event ended and on again within one read's moment: that row again.
      on conflict (lower(title), source_name, coalesce(starts_at, '-infinity'::timestamptz)) do update set
        blurb = excluded.blurb, ends_at = excluded.ends_at, source_url = excluded.source_url, town = excluded.town,
        fetched_at = excluded.fetched_at
      returning id into v_id;
      insert into private.warnings (town, event, news_id) values (p_town, a ->> 'event', v_id);
      n_new := n_new + 1;
    else
      update public.board_items set title = a ->> 'title', blurb = nullif(a ->> 'words', ''),
        ends_at = (a ->> 'ends')::timestamptz, source_url = a ->> 'url', town = a ->> 'area', fetched_at = p_now
      where id = v_id;
      n_on := n_on + 1;
    end if;
  end loop;
  return jsonb_build_object('new', n_new, 'on', n_on, 'ended', n_off);
end;
$$;

revoke execute on function public.save_warnings(text, jsonb, timestamptz) from public, anon, authenticated;
grant execute on function public.save_warnings(text, jsonb, timestamptz) to service_role;

alter policy "own comments insert" on public.event_comments
  with check (event_comments.user_id = (select auth.uid()) and event_comments.status = 'pending'
              and event_comments.checked_at is null
              and (exists (select 1 from public.club_events e
                           where e.id = event_comments.event_id and e.kind = 'post' and e.status = 'approved'
                             and private.shows_poster(e.submitted_by))
                   or exists (select 1 from public.board_items b
                              where b.id = event_comments.news_id and b.status in ('published', 'community')
                                and b.category in ('business', 'announcement', 'campus', 'school', 'road', 'warning'))));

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
    -- A warning at its end; with none given, 30 minutes after the last read that still saw it (BP app friends 35).
    select case when b.category = 'warning' then coalesce(b.ends_at, b.fetched_at + interval '30 minutes')
                when d.last_day is not null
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
    and b.category in ('business', 'announcement', 'campus', 'school', 'road', 'warning')
    and nullif(btrim(b.source_url), '') is not null
    and b.published_at <= p_now
    and l.leaves_at > p_now
$$;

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
      where b.status in ('published', 'community') and b.team_ids is null and b.category <> 'warning'
        and b.published_at > p_now - interval '30 days' and b.published_at <= p_now
        and (b.newsroom or b.status = 'community' or b.category = 'school' and private.is_school_closing(b.id))
        and not exists (select 1 from public.community_stories s where s.news_id = b.id)), p_now) n
    union all
    -- A warning on now (BP app friends 35): news_cards keeps it until its end.
    select n.*, n.leaves_at
    from private.news_cards(array(
      select b.id from public.board_items b
      where b.category = 'warning' and b.status = 'community' and b.published_at <= p_now
        and coalesce(b.ends_at, 'infinity') > p_now), p_now) n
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
         || case when n.category = 'warning' then jsonb_build_object('warning', (
              select jsonb_build_object('area', b.town, 'ends_at', b.ends_at) from public.board_items b where b.id = n.id))
            else '{}'::jsonb end
  from cards n
  cross join me
  where not exists (select 1 from public.feed_mutes m where m.user_id = auth.uid() and m.host = n.source_name)
    and not exists (select 1 from public.news_hides h where h.user_id = auth.uid() and h.item_id = n.id)
    and (me.adult or not private.adults_only(n.place_entry_id, null, n.title || ' ' || coalesce(n.blurb, '')))
  order by n.category = 'warning' desc, case when n.category = 'warning' then n.stays end, n.shows_at desc, n.id
$$;
