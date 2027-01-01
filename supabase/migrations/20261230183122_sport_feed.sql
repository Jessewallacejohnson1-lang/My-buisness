-- A sport opens as its own feed (BP app school-search 15; Jesse's yes at Check-in 1, 2026-12-30: "yes to all", to the
-- plan and by name to this new read). A tap on a sport on Search's Sports page reads sport_feed once: the sport's coming
-- games, its finals, its other Events (meets, tournaments, things to join) and its News, each as the card the Town feed
-- draws. Add only: two private helpers and one public read; no row and no other function changes.
--
--   p_words  the sport's own words, as the app's LocalSports lists them (basketball; swim, swimming; cross country).
--            A word that is no sport's is dropped (private.sport_words), so nobody asks the private Tags for anything else.
--   games    two-team games, today to 13 days on: by day, then level (1 college and town teams, 2 high school), then a
--            followed team's, then start time. Each row {card, level}.
--   scores   two-team games with a final, 10 days back to today, newest day first. Each row {card, level}.
--   events   the sport's other Events: one to watch (a meet, a tournament) today to 13 days on, anything else (youth
--            soccer, an open gym) to 60 days on, soonest first. Each row {card, watch}.
--   news     the sport's News of the last 30 days, newest first, at most 20: get_community_stories' row and rules.
--
-- Which Event is the sport's: a word of p_words whole in its sport or its activity's name, or a Tag that names the
-- sport (private.sport_tagged). Who sees it: get_day_games' rules (approved, no Group's, not friends-only, not called
-- off, private.events_shown_to less private.events_hidden_by), with two differences for this page:
--   - a followers-only game or meet shows to everyone here (Jesse, 2026-12-30: yes to away games and meets on a
--     sport's page; Town keeps them for followers, town-feed 93). A followers-only Event that is neither stays out.
--   - varsity and up only, followed or not: private.events_shown_to's own title test, on the title and the sport, and
--     nothing middle school (a sport's teams are high school and up).
--
-- Roll back: drop function public.sport_feed(text[], timestamptz); drop function private.sport_tagged(text[]);
--            drop function private.sport_words(text[]);

-- The words a sport may be asked by: LocalSports.all's, iOS BlockParty/Features/Search/LocalSports.swift. A sport
-- added there adds its words here (SportFeedTests holds the two lists together).
create function private.sport_words(p_words text[])
returns text[]
language sql
immutable
set search_path = ''
as $$
  select coalesce(array_agg(distinct w), '{}'::text[])
  from unnest(p_words) w
  where w = any (array['basketball', 'hockey', 'wrestling', 'swim', 'swimming', 'ski', 'skiing', 'gymnastics',
                       'football', 'volleyball', 'soccer', 'cross country', 'baseball', 'softball', 'track', 'golf',
                       'tennis', 'lacrosse'])
$$;
revoke execute on function private.sport_words(text[]) from public;
grant execute on function private.sport_words(text[]) to anon, authenticated;

-- The Events and News whose Tags name the sport. Tags are private (20261125025214_card_tags.sql), so this runs as its
-- owner and answers ids alone, for a sport's own words alone. A Tag is one squashed word ("boysbasketball",
-- "trackandfield", "Nordicskiing"): lowercased and with a leading boys or girls off, it names the sport when it is the
-- word with its spaces out, or ends with it (a word of 6 letters or more: skiing takes alpineskiing, ski does not take
-- skincare, track does not take soundtrack), or starts with it and "and" (track takes trackandfield).
create function private.sport_tagged(p_words text[])
returns table (event_id uuid, news_id uuid)
language sql
stable
security definer
set search_path = ''
as $$
  select t.event_id, t.news_id
  from private.card_tags t
  where exists (
    select 1
    from unnest(t.words) tag
    cross join lateral (select regexp_replace(lower(tag), '^(boys|girls)', '') as bare) b
    join (select replace(w, ' ', '') as word from unnest(private.sport_words(p_words)) w) s
      on b.bare = s.word
      or (length(s.word) >= 6 and right(b.bare, length(s.word)) = s.word)
      or left(b.bare, length(s.word) + 3) = s.word || 'and')
$$;
revoke execute on function private.sport_tagged(text[]) from public;
grant execute on function private.sport_tagged(text[]) to anon, authenticated;

create function public.sport_feed(p_words text[], p_now timestamptz default now())
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  with today as (select (p_now at time zone 'America/Chicago')::date as d),
  words as (select w from unnest(private.sport_words(p_words)) w),
  tagged as materialized (select g.event_id, g.news_id from private.sport_tagged(p_words) g),
  -- Under 18, as get_community_stories asks it: signed out or no birthday counts as grown.
  me as (
    select p.birthday is null or p.birthday <= (p_now at time zone 'America/Chicago')::date - interval '18 years' as adult
    from (select 1) one
    left join public.town_profiles p on p.user_id = auth.uid()
  ),
  ev as materialized (
    select e.id, e.event_date as day, private.start_minutes(e.start_time) as mins, e.title, x.game, x.watch,
           e.final_score is not null as final,
           case when 'high_school' = any(e.interests) then 2 else 1 end as level
    from public.club_events e
    cross join today t
    cross join lateral (
      select coalesce(cardinality(e.team_ids) = 2 and e.sport is not null, false) as game,
             coalesce(e.category = 'watch_sports' or 'watch_sports' = any(e.interests), false) as watch) x
    where e.status = 'approved' and e.kind = 'event' and e.club_id is null
      and not coalesce(e.friends_only, false) and e.cancelled_at is null
      and e.event_date between t.d - 10 and t.d + 60
      and (exists (select 1 from words s
                   where position(' ' || s.w || ' ' in ' ' || lower(regexp_replace(
                           coalesce(e.sport, e.activity_name, ''), '[^a-zA-Z]+', ' ', 'g')) || ' ') > 0)
           or e.id in (select g.event_id from tagged g where g.event_id is not null))
      and (not coalesce(e.followers_only, false) or x.game or x.watch)
      and not coalesce('middle_school' = any(e.interests), false)
      and concat_ws(' ', e.title, e.sport) !~* ' · (JV|[A-C][0-9]?-squad|[0-9]+th|MS|Middle school)\M'
      -- Only what a part below shows: a game coming or with its final, another Event coming.
      and case when x.game then e.event_date between t.d and t.d + 13 or (e.final_score is not null and e.event_date <= t.d)
               when x.watch then e.event_date between t.d and t.d + 13
               else e.event_date >= t.d end
  ),
  shown as (
    select s.id from private.events_shown_to(array(select v.id from ev v), p_now) s(id)
    except
    select h.id from private.events_hidden_by(array(select v.id from ev v)) h(id)
  ),
  -- A team, or an activity, the reader follows: as get_day_games asks it.
  followed as (
    select e.id
    from public.club_events e
    where e.id in (select s.id from shown s)
      and (exists (select 1 from public.town_follows f join public.teams t on t.uuid = f.target_id
                   where f.follower_id = auth.uid() and f.target_type = 'team'
                     and t.id = any(array_append(e.team_ids, e.activity_team)))
           or exists (select 1 from public.town_follows f join public.team_activities a on a.id = f.target_id
                      where f.follower_id = auth.uid() and f.target_type = 'activity'
                        and public.activity_has_event(a, e)))
  ),
  placed as (
    select v.*, ec.card, v.id in (select f.id from followed f) as mine
    from ev v
    join private.event_cards(array(select s.id from shown s)) ec on ec.id = v.id
  ),
  news as (
    select jsonb_build_object(
             'id', n.id, 'title', n.title, 'image_url', n.image_url, 'source_name', n.source_name,
             'created_at', n.shows_at, 'leaves_at', n.published_at + interval '30 days',
             'place_picture', n.place_picture, 'description', n.blurb,
             'kind', 'news'::text, 'source_url', n.source_url,
             'poster', nullif(coalesce(n.poster, '{}'::jsonb)
                              || jsonb_strip_nulls(jsonb_build_object('comments', nullif(private.comment_count(n.id), 0))),
                              '{}'::jsonb),
             'heart_count', n.heart_count, 'hearted', n.hearted) as story,
           n.published_at, n.id
    from public.board_items b
    cross join lateral private.news_cards(array[b.id], b.published_at) n
    cross join me
    where b.id in (select g.news_id from tagged g where g.news_id is not null)
      and b.published_at > p_now - interval '30 days' and b.published_at <= p_now
      and not exists (select 1 from public.feed_mutes m where m.user_id = auth.uid() and m.host = n.source_name)
      and not exists (select 1 from public.news_hides h where h.user_id = auth.uid() and h.item_id = n.id)
      and (me.adult or not private.adults_only(n.place_entry_id, null, n.title || ' ' || coalesce(n.blurb, '')))
    order by n.published_at desc, n.id
    limit 20
  )
  select jsonb_build_object(
    'games', coalesce((select jsonb_agg(jsonb_build_object('card', p.card, 'level', p.level)
                                        order by p.day, p.level, p.mine desc, p.mins nulls last, p.title, p.id)
                       from placed p where p.game and p.day >= t.d), '[]'::jsonb),
    'scores', coalesce((select jsonb_agg(jsonb_build_object('card', p.card, 'level', p.level)
                                         order by p.day desc, p.level, p.mine desc, p.mins nulls last, p.title, p.id)
                        from placed p where p.game and p.final), '[]'::jsonb),
    'events', coalesce((select jsonb_agg(jsonb_build_object('card', p.card, 'watch', p.watch)
                                         order by p.day, p.mins nulls last, p.title, p.id)
                        from placed p where not p.game), '[]'::jsonb),
    'news', coalesce((select jsonb_agg(n.story order by n.published_at desc, n.id) from news n), '[]'::jsonb))
  from today t
$$;
revoke execute on function public.sport_feed(text[], timestamptz) from public;
grant execute on function public.sport_feed(text[], timestamptz) to anon, authenticated;
