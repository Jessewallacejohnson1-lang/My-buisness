-- sport_feed (school-search 17): each coming varsity game carries that day's lower games of the same two teams in the
-- same sport, JV, then B-squad, C-squad, C2-squad (Jesse, 2027-01-01: "make sure under sports it pulls jv and such under
-- vrsitys card"). They are followers-only in Town; on a sport's page everyone sees them (his yes, 2027-01-01). The age,
-- hidden and muted rules hold for them as for every other game.
--   games: [{card, level, levels: [{level: 'JV', card}]}]
-- A lower game with no varsity game that day stays out, as do 9th grade and under. Scores stay varsity. A pair that
-- meets twice in a day carries them once, on its first game.
--
-- Adds one key and nothing else: a new body for one function, copied from 20270101085222_sport_feed_kept_pairs.sql and
-- made with `create or replace` so its grants stay. An app that doesn't know `levels` reads as before.
--
-- Undo: run 20270101085222_sport_feed_kept_pairs.sql again.

create or replace function public.sport_feed(p_words text[], p_now timestamptz default now())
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
           case when 'high_school' = any(e.interests) then 2 else 1 end as level,
           -- A lower game's level (null, varsity), and what it shares with its varsity game: the two teams and the sport.
           x.low, array[least(e.team_ids[1], e.team_ids[2]), greatest(e.team_ids[1], e.team_ids[2])] as sides,
           regexp_replace(e.sport, ' · (JV|[A-C][0-9]?-squad)$', '') as played
    from public.club_events e
    cross join today t
    cross join lateral (
      select coalesce(cardinality(e.team_ids) = 2 and e.sport is not null, false) as game,
             coalesce(e.category = 'watch_sports' or 'watch_sports' = any(e.interests), false) as watch,
             case when cardinality(e.team_ids) = 2 then substring(e.sport from ' · (JV|[A-C][0-9]?-squad)$') end as low) x
    where e.status = 'approved' and e.kind = 'event' and e.club_id is null
      and not coalesce(e.friends_only, false) and e.cancelled_at is null
      and e.event_date between t.d - 10 and t.d + 60
      and (exists (select 1 from words s
                   where position(' ' || s.w || ' ' in ' ' || lower(regexp_replace(
                           coalesce(e.sport, e.activity_name, ''), '[^a-zA-Z]+', ' ', 'g')) || ' ') > 0)
           or e.id in (select g.event_id from tagged g where g.event_id is not null))
      and (not coalesce(e.followers_only, false) or x.game or x.watch)
      and not coalesce('middle_school' = any(e.interests), false)
      and (x.low is not null
           or concat_ws(' ', e.title, e.sport) !~* ' · (JV|[A-C][0-9]?-squad|[0-9]+th|MS|Middle school)\M')
      -- Only what a part below shows: a game coming or with its final, another Event coming.
      and case when x.low is not null then e.event_date between t.d and t.d + 13
               when x.game then e.event_date between t.d and t.d + 13 or (e.final_score is not null and e.event_date <= t.d)
               when x.watch then e.event_date between t.d and t.d + 13
               else e.event_date >= t.d end
  ),
  shown as (
    select s.id from private.events_shown_to(array(select v.id from ev v), p_now) s(id)
    except
    select h.id from private.events_hidden_by(array(select v.id from ev v)) h(id)
  ),
  -- The kept Events of the activities the reader stars, read once: it runs as its caller, as get_day_games does.
  my_kept as materialized (
    select distinct k.event_id as id
    from private.activity_events_of(array(
      select a.id from public.town_follows f join public.team_activities a on a.id = f.target_id
      where f.follower_id = auth.uid() and f.target_type = 'activity')) k
  ),
  -- A team, or an activity, the reader follows: as get_day_games asks it.
  followed as (
    select e.id
    from public.club_events e
    where e.id in (select s.id from shown s)
      and (exists (select 1 from public.town_follows f join public.teams t on t.uuid = f.target_id
                   where f.follower_id = auth.uid() and f.target_type = 'team'
                     and t.id = any(array_append(e.team_ids, e.activity_team)))
           or e.id in (select k.id from my_kept k))
  ),
  placed as (
    select v.*, ec.card, v.id in (select f.id from followed f) as mine
    from ev v
    join private.event_cards(array(select s.id from shown s)) ec on ec.id = v.id
  ),
  lower_games as (
    select v.id, jsonb_agg(jsonb_build_object('level', l.low, 'card', l.card)
                           order by l.low <> 'JV', l.low collate "C", l.mins nulls last, l.id) as levels
    from (select distinct on (p.day, p.sides, p.played) p.id, p.day, p.sides, p.played
          from placed p cross join today t
          where p.game and p.low is null and p.day >= t.d
          order by p.day, p.sides, p.played, p.mins nulls last, p.id) v
    join placed l on l.low is not null and l.day = v.day and l.sides = v.sides and l.played = v.played
    group by v.id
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
    'games', coalesce((select jsonb_agg(jsonb_build_object('card', p.card, 'level', p.level,
                                                           'levels', coalesce(w.levels, '[]'::jsonb))
                                        order by p.day, p.level, p.mine desc, p.mins nulls last, p.title, p.id)
                       from placed p left join lower_games w on w.id = p.id
                       where p.game and p.low is null and p.day >= t.d), '[]'::jsonb),
    'scores', coalesce((select jsonb_agg(jsonb_build_object('card', p.card, 'level', p.level)
                                         order by p.day desc, p.level, p.mine desc, p.mins nulls last, p.title, p.id)
                        from placed p where p.game and p.low is null and p.final), '[]'::jsonb),
    'events', coalesce((select jsonb_agg(jsonb_build_object('card', p.card, 'watch', p.watch)
                                         order by p.day, p.mins nulls last, p.title, p.id)
                        from placed p where not p.game), '[]'::jsonb),
    'news', coalesce((select jsonb_agg(n.story order by n.published_at desc, n.id) from news n), '[]'::jsonb))
  from today t
$$;
