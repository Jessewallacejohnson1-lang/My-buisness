-- The Event of the day is each person's own (BP app event-of-the-day 05; Jesse, 2026-12-24: "yes to all 3"). It used to
-- come only from the morning's nine picks. Now a signed-in person's comes from every Event today their Town feed may show
-- them, when one fits them well enough, and it comes before the picks that share nothing with them; else the morning's
-- pick, as before. Signed out, nothing changes. A day with no picks written keeps its own rule. No column or row is added or removed; private.town_feed stays as it is.

-- 20261224043937_event_of_the_day_own_people.sql's, word for word but `asked`, `feed`'s host and name, `fits`, `mine` and `picked`.
create or replace function public.get_event_of_the_day(p_now timestamptz default now())
returns table (
  id uuid,
  recurrence text,
  leaves_at timestamptz,
  reason text,
  reason_name text,
  score jsonb,
  heart_count int,
  hearted boolean,
  club_id uuid,
  in_club boolean,
  -- The Event card (codebase-health-2 02), alone with the feed's own (03).
  card jsonb
)
language sql
stable
security invoker
set search_path = public
as $$
  with town as (
    select 'st-joseph-mn'::text as town, (p_now at time zone 'America/Chicago')::date as today
  ),
  written as (
    select s.event_id, s.rank from public.daily_standouts s, town
    where s.town = town.town and s.day = town.today
  ),
  -- What it reads of the Town feed (feed-load): signed out, the morning's picks; signed in, or with none written,
  -- every Event that day too (event-of-the-day 05). Each comes with the rest of its host's Events, which is all the
  -- feed's order among them reads.
  asked as (
    select array(select w.event_id from written w
                 union
                 select e.id from public.club_events e, town
                 where e.event_date = town.today
                   and (auth.uid() is not null or not exists (select 1 from written))) as ids
  ),
  -- Today's Events as the caller's Town feed has them, in its order: on now or still to come
  -- (the feed lets one go at its leaves_at), not called off.
  feed as (
    select f.*,
           -- Its interests as the feed matches them: the tagger's, else its writer's one.
           case when e.interests_tagged_at is not null then e.interests else array[e.category] end as tags,
           coalesce(e.importance, 3) as importance,
           coalesce(e.club_id::text, e.source_name, e.submitted_by::text, '') as host,
           lower(btrim(e.title)) as name,
           -- The hour it starts, read as the feed reads "7 PM", "7:30 pm", "noon", "19:00": the
           -- same patterns as private.town_feed's start_minutes; change both together.
           case
             when e.all_day then null
             when lower(btrim(e.start_time)) = 'noon' then 12
             when m12 is not null and m12[1]::int between 1 and 12 then m12[1]::int % 12 + case when m12[3] = 'p' then 12 else 0 end
             when m24 is not null and m24[1]::int < 24 then m24[1]::int
           end as hour
    from private.town_feed(p_now, false, (select a.ids from asked a)) with ordinality f
    join public.club_events e on e.id = f.id
    cross join town
    cross join lateral (select
      regexp_match(lower(btrim(e.start_time)), '^(\d{1,2})(?::(\d{2}))?\s*([ap])\.?m\.?$') as m12,
      regexp_match(btrim(e.start_time), '^(\d{1,2}):(\d{2})(?::\d{2})?$') as m24) t
    -- Its day, time and called-off are its own row's; the feed's Event rows send them only in the card (03).
    -- Who may get which Event here, a game, a meet or a followers-only Event, is the feed's rule for this read
    -- (private.town_feed's p_only, event-of-the-day 01).
    where f.kind = 'event' and e.event_date = town.today and e.cancelled_at is null
      -- Standing things that repeat (weekly trivia) never go here, picked or not (daily-tab 14).
      and f.recurrence is null
  ),
  parts as (
    -- Morning before noon (all day or untimed counts as morning), afternoon to 5 PM, evening.
    select f.*, case when f.hour is null or f.hour < 12 then 1 when f.hour < 17 then 2 else 3 end as part
    from feed f
  ),
  me as (
    select coalesce((select p.interests from public.town_profiles p where p.user_id = auth.uid()),
                    '{}'::text[]) as interests
  ),
  -- How well each fits you: your Interests it has, and one each for something you follow (a team, a Place, a page, a
  -- Group you're in, as the feed's reason says) and a friend Going (event-of-the-day 05; Jesse, 2026-12-24).
  fits as (
    select p.*, w.rank,
           -- Interests one tap picks are one thing in common (the Interests step's circles, `Interests.rows` in the app), or
           -- one pick would count twice; so are Watch sports and the schools, or every school game would have two.
           (select count(distinct case
                     when x in ('watch_sports', 'high_school', 'middle_school', 'college', 'campus') then 'school'
                     when x in ('live_music', 'art_theater', 'crafts', 'books', 'talks') then 'arts'
                     when x in ('coffee', 'dining') then 'food'
                     when x in ('games', 'festivals', 'bars') then 'fun'
                     when x in ('outdoors', 'lakes_biking') then 'outdoors'
                     when x in ('health', 'play_sports') then 'health'
                     when x in ('town_meetings', 'volunteering') then 'city'
                     else x end) from unnest(t.both) x) + l.n as fit,
           -- A poster the app will draw: with a photo that isn't its place's cover (`todaysPicks`), and no game whose final is in.
           p.reason is distinct from 'final' and (nullif(p.card->>'image_url', '') is not null
            or coalesce(p.card->'place_picture'->>'kind' = 'photo' and p.card->'place_picture'->'cover' is null, false)) as drawn
    from parts p
    cross join me
    cross join lateral (select array(select unnest(p.tags) intersect select unnest(me.interests)) as both) t
    cross join lateral (select (p.reason = 'follow')::int
                               + (jsonb_array_length(coalesce(p.card->'friends_going', '[]'::jsonb)) > 0)::int as n) l
    left join written w on w.event_id = p.id
  ),
  -- Each part's Event that fits you best. One the morning didn't pick needs two things in common, or one you follow, and
  -- a photo. It is never routine business, a show that also ran in the 3 days before (the morning job's `first_day_only`),
  -- or from a host you said Not interested to. One the app can't draw fits nobody. A tie goes to the morning's picks by
  -- rank, then to importance and the earlier start. Going doesn't move it.
  mine as (
    select distinct on (s.part) s.* from fits s
    where s.rank is not null
       or (exists (select 1 from written) and s.importance > 1 and (s.fit >= 2 or s.reason = 'follow')
           and s.drawn
           and not exists (select 1 from public.club_events d cross join town
                           where d.event_date between town.today - 3 and town.today - 1
                             and d.kind = 'event' and d.status = 'approved' and lower(btrim(d.title)) = s.name)
           and not exists (select 1 from private.my_not_interested() n
                           join public.club_events h on h.id = n.item_id
                           where n.lowers and s.host <> ''
                             and s.host = coalesce(h.club_id::text, h.source_name, h.submitted_by::text, '')))
    order by s.part, case when s.drawn then s.fit else 0 end desc, s.rank nulls last, s.importance desc, s.hour nulls last, s.id
  ),
  -- The job wrote nothing today: the feed's top Event, never routine business (importance 1). One
  -- you're Going to comes first, since the feed lowers an Event you acted on and Going would
  -- otherwise hand its spot to the next.
  fallback as (
    select p.* from parts p
    where p.importance > 1 and not exists (select 1 from written)
    order by coalesce((p.card->>'going')::boolean, false) desc, p.ordinality
    limit 1
  ),
  -- Yours first (Jesse, 2026-12-24): the app shows the earliest pick, so while one that shares something with you is on or
  -- still to come, the parts' picks that share nothing wait. The app shows a poster once a day, so they are back once you
  -- have seen yours: from half an hour after or your second look, so nothing changes in the visit you're on.
  picked as (
    select m.id, m.part, m.ordinality from mine m
    where m.fit > 0
       or not exists (select 1 from mine y cross join town
                      where y.fit > 0 and y.drawn
                        and not exists (select 1 from private.my_seen(p_now) v
                                        where v.item_id = y.id and v.day = town.today
                                          and (v.times > 1 or v.last_at < p_now - interval '30 minutes')))
    union all
    select f.id, f.part, f.ordinality from fallback f
  )
  select f.id, f.recurrence, f.leaves_at, f.reason, f.reason_name, f.score, f.heart_count, f.hearted,
         f.club_id, f.in_club, f.card
  from picked k
  join feed f on f.id = k.id
  order by k.part, k.ordinality;
$$;
grant execute on function public.get_event_of_the_day(timestamptz) to anon, authenticated;
