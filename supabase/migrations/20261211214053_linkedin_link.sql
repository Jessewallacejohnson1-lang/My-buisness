-- LinkedIn for networking (BP app docs/plans/friends/issues/10-linkedin-for-networking.md): a
-- neighbour who picked Business & networking pastes their LinkedIn profile link, and only neighbours
-- who also picked it see it on their Profile. LinkedIn gives new apps no profile link, so the app
-- takes only a pasted link and writes it in one shape: https://www.linkedin.com/in/<name>/.

-- LinkedIn's own names are 3 to 100 letters; a non-Latin one comes percent-encoded, so longer. "me"
-- (linkedin.com/in/me/, everyone's own page) is too short to pass.
alter table public.town_profiles add column if not exists linkedin_url text
  check (linkedin_url is null or (linkedin_url ~ '^https://www\.linkedin\.com/in/[A-Za-z0-9_%-]{3,}/$'
                                  and char_length(linkedin_url) <= 1000));

-- Others see it, so only a real account sets it, as the bio (20261025150000_profile_bio_cover.sql).
create policy "real accounts set linkedin" on public.town_profiles
  as restrictive for insert to authenticated
  with check (linkedin_url is null or (select public.is_real_account()));

create policy "real accounts change linkedin" on public.town_profiles
  as restrictive for update to authenticated
  using (true)
  with check (linkedin_url is null or (select public.is_real_account()));

-- get_profile gains linkedin_url; the rest is 20261122031709_private_groups.sql's, unchanged.
drop function public.get_profile(uuid);

create function public.get_profile(p_user uuid)
returns table (bio text, cover_url text, friends int, group_ids uuid[], both_going uuid[], following int, followers int,
               linkedin_url text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
begin
  if p_user is distinct from me and not private.findable(p_user) then
    return;
  end if;
  return query
    select nullif(btrim(p.bio), ''),
           -- Only a picture in their own folder of our avatars bucket, as neighbor_row's photo.
           case when p.cover_url like 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/avatars/'
                                     || p.user_id::text || '/%' then p.cover_url end,
           (select count(*)::int
            from private.friendships f
            cross join lateral (select case when f.a = p_user then f.b else f.a end as other) o
            where p_user in (f.a, f.b) and (o.other = me or private.findable(o.other))),
           -- A private Group the reader isn't in stays off it (start-a-group 03).
           array(select m.club_id from public.club_members m
                 where m.user_id = p_user and private.sees_members(m.club_id) order by m.created_at),
           case when p_user <> me and p.plans_to_friends and private.relation(me, p_user) = 'friends' then
             array(select e.id
                   from public.club_events e
                   join public.event_rsvps a on a.event_id = e.id and a.user_id = me
                   join public.event_rsvps b on b.event_id = e.id and b.user_id = p_user
                   where e.status = 'approved' and e.kind = 'event' and e.cancelled_at is null
                     and coalesce(e.end_at, (e.event_date + 1)::timestamp at time zone 'America/Chicago') > now()
                   order by e.event_date, e.start_time, e.id
                   limit 3)
           else '{}'::uuid[] end,
           -- my_follows' rows for p_user, as the reader may see them.
           (select count(*)::int
            from public.town_follows t
            where t.follower_id = p_user
              and case t.target_type
                    when 'profile' then exists (select 1 from public.town_profiles x where x.user_id = t.target_id)
                                        and (t.target_id = me or private.findable(t.target_id))
                    when 'place' then exists (select 1 from public.places pl where pl.id = t.target_id)
                    when 'team' then exists (select 1 from public.teams tm where tm.uuid = t.target_id)
                    when 'page' then exists (select 1 from public.town_pages pg where pg.id = t.target_id)
                    when 'board' then exists (select 1 from public.city_boards b where b.id = t.target_id)
                    else false
                  end),
           -- People following p_user, counted as my_followers lists them: only people the reader may
           -- find, the reader included.
           (select count(*)::int
            from public.town_follows t
            join public.town_profiles x on x.user_id = t.follower_id
            where t.target_type = 'profile' and t.target_id = p_user
              and (t.follower_id = me or private.findable(t.follower_id))),
           -- Their LinkedIn: yours to you, else only when you both picked Business & networking.
           case when p_user = me
                  or ('networking' = any(p.interests)
                      and exists (select 1 from public.town_profiles r
                                  where r.user_id = me and 'networking' = any(r.interests)))
                then p.linkedin_url end
    from public.town_profiles p
    where p.user_id = p_user;
end;
$$;

revoke execute on function public.get_profile(uuid) from public, anon;
grant execute on function public.get_profile(uuid) to authenticated;
