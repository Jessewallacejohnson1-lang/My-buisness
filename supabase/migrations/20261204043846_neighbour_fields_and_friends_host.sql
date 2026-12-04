-- Two backend safety gaps from the data audit (BP app data-audit 06).
--
-- SEC-01: a neighbour's own Event could name any businesses as its partners. claim_submit never looked at
-- collab_entry_ids, and moderate-post never reads it, so an approved Event would show those businesses as its
-- hosts. claim_submit now refuses a row carrying partners, or any other field only the morning job and the
-- game and weather readers set: called_off_by, signups_closed_by, player_stats, source_words and
-- importance_signals. The app never sends any of them for a neighbour. Copied from
-- 20261125195811_importance_one_to_five.sql; the new lines are the two after `e.rechecked_at is null`.
--
-- SEC-05: event_host returned a friends-only post's poster to anyone holding its id, signed out too, while the
-- table's own rule hides that post from strangers. It now returns nothing unless the caller may see the post,
-- the same test as the "read events" rule. Copied from 20261201185804_card_host.sql; the new lines are the
-- `where exists` at the end.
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
begin
  perform pg_advisory_xact_lock(hashtextextended('claim_submit:' || p_user::text, 0));
  if (select count(*) from public.club_events
      where submitted_by = p_user and checked_at > now() - interval '24 hours') >= 10 then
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
        (e.kind = 'event' and not e.friends_only and e.tagged is null and e.at_names is null)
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

create or replace function public.event_host(p_event uuid)
returns table (target_type text, target_id uuid, name text, kind text, picture text, picture_kind text,
               friend boolean)
language sql
stable
security definer
set search_path = ''
as $$
  -- Each target once, the host's row first: a list that names its host again adds no second row.
  select y.target_type, y.target_id, y.name, y.kind, y.picture, y.picture_kind, y.friend
  from (
  select distinct on (x.target_id) x.*
  from (
    select h ->> 'target_type', (h ->> 'target_id')::uuid, h ->> 'name', h ->> 'kind', h ->> 'picture', h ->> 'picture_kind',
           h ->> 'target_type' = 'profile' and auth.uid() is not null
             and private.relation(auth.uid(), (h ->> 'target_id')::uuid) = 'friends' as friend,
           0::bigint as ord
    from (select private.card_host(p_event) as h) c
    where c.h is not null
    union all
    -- The places it was made with (town-feed 58), after the host.
    select 'place'::text, pl.id, pl.name, pl.primary_type, pic ->> 'url', pic ->> 'kind', false, k.n
    from public.club_events e
    cross join lateral unnest(e.collab_entry_ids) with ordinality k(entry, n)
    join public.places pl on pl.entry_id = k.entry
    cross join lateral (select public.place_picture(pl.entry_id) as pic) pp
    where e.id = p_event and e.club_id is null and e.status = 'approved'
  ) x (target_type, target_id, name, kind, picture, picture_kind, friend, ord)
  order by x.target_id, x.ord
  ) y
  -- A friends-only post's host only for whoever may see it (data-audit 06), as the "read events" rule says.
  where exists (select 1 from public.club_events e
                where e.id = p_event and (not e.friends_only or private.sees_post(e.submitted_by)))
  order by y.ord
$$;
