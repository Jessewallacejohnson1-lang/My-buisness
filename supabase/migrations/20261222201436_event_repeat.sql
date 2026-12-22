-- Repeat on a new Event (BP app backlog 100; Jesse, 2026-12-22: "yes to all 3", then "yes" to the plan, naming both
-- changes). Each date of a repeating Event is its own row, joined by one series link:
--   1. club_events.series_id, null for every Event today (adds only). Not plain `series`: the Town feed reads `e.*` beside
--      its own `series` (the title-and-host key), and a column of that name made the feed's every read ambiguous.
--   2. claim_submit, 20261222164908_friends_events.sql's word for word but two lines: its day's 10 count a series once
--      (count distinct coalesce(series_id, id)), so the other dates of a series already counted never push it over; and a
--      post never carries a series. A date only rides on its series' count while it is the same Event (title, poster),
--      on a day no other checked date of it has, and the series stays at 93 checked dates at most (every day for 3
--      months), so a series can't carry other Events past the 10.
-- Stories: tests/event_repeat.test.mjs.

-- 1.
alter table public.club_events add column series_id uuid;
comment on column public.club_events.series_id is
  'A repeating Event''s link: every date of it has the same one, each its own Event (BP app backlog 100). Null for a one-off.';

-- 2.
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
  v_series uuid;  -- backlog 100: a repeating Event's dates share it
  v_title text;
  v_day date;
begin
  select e.as_place, e.as_page, e.series_id, e.title, e.event_date into v_place, v_page, v_series, v_title, v_day
  from public.club_events e where e.id = p_event and e.submitted_by = p_user;
  -- business-accounts 09: only someone who runs it posts as it, and the day's 10 are the Place's (one lock per Place).
  if not private.runs_as(p_user, v_place, v_page) then
    return false;
  end if;
  perform pg_advisory_xact_lock(hashtextextended('claim_submit:' || coalesce(v_place, v_page::text, p_user::text), 0));
  -- backlog 100: a series counts once. A date whose series already counted today goes through, while it is the same
  -- Event on a day of its own and the series stays inside every day for 3 months (93 dates); any other counts as one
  -- more of the day's 10.
  if not (v_series is not null
          and exists (select 1 from public.club_events s
                      where s.series_id = v_series and s.checked_at > now() - interval '24 hours'
                        and s.submitted_by = p_user and s.as_place is not distinct from v_place
                        and s.as_page is not distinct from v_page and s.title = v_title)
          and not exists (select 1 from public.club_events s
                          where s.series_id = v_series and s.id <> p_event and s.checked_at is not null
                            and (s.event_date = v_day or s.title <> v_title or s.submitted_by <> p_user))
          and (select count(*) from public.club_events s where s.series_id = v_series and s.checked_at is not null) < 93)
     and (select count(distinct coalesce(series_id, id)) from public.club_events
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
        or (e.kind = 'post' and e.series_id is null and e.event_date is null and e.start_time is null and e.end_at is null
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
