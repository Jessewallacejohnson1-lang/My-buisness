-- Your links (BP app docs/plans/you-tab/issues/19-edit-profile-links.md): Edit profile holds an Instagram, a Facebook and
-- a LinkedIn link, and the Profile shows each as its logo. Jesse's yes, 2026-12-29: "yes to all i agree", to adding an
-- Instagram and a Facebook link to each profile and setting who can see all three: anyone who can open the Profile;
-- under 18, friends only. No birthday counts as under 18.
--
-- LinkedIn followed "you both picked Business & networking" until now (20261211214053_linkedin_link.sql); no row held a
-- link on 2026-12-29, so nobody's is shown to more people than they were told.
--
-- get_profile gains instagram_url and facebook_url, last; the rest is 20261226071935_profile_color.sql's, unchanged.
-- Undo: that file's function again, then take the two columns off.

-- Each in the one shape the app writes (`ProfileSite.link`). Facebook has three kinds of profile link: a name, a number,
-- and the short one its app's Copy link gives.
alter table public.town_profiles
  add column if not exists instagram_url text
    check (instagram_url is null or instagram_url ~ '^https://www\.instagram\.com/[a-z0-9._]{1,30}/$'),
  add column if not exists facebook_url text
    check (facebook_url is null
           or facebook_url ~ '^https://www\.facebook\.com/([A-Za-z0-9.-]{3,100}/|profile\.php\?id=[0-9]{5,20}|share/[A-Za-z0-9]{6,40}/)$');

-- Others see them, so only a real account sets one, as linkedin_url.
create policy "real accounts set links" on public.town_profiles
  as restrictive for insert to authenticated
  with check ((instagram_url is null and facebook_url is null) or (select public.is_real_account()));

create policy "real accounts change links" on public.town_profiles
  as restrictive for update to authenticated
  using (true)
  with check ((instagram_url is null and facebook_url is null) or (select public.is_real_account()));

drop function public.get_profile(uuid);

create function public.get_profile(p_user uuid)
returns table (bio text, cover_url text, friends int, group_ids uuid[], both_going uuid[], following int, followers int,
               linkedin_url text, color text, instagram_url text, facebook_url text)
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
           -- Their links, all three by one rule (`links.shown` below).
           case when links.shown then p.linkedin_url end,
           -- The color they picked (backlog 133): anyone who may open the Profile.
           p.color,
           case when links.shown then p.instagram_url end,
           case when links.shown then p.facebook_url end
    from public.town_profiles p
    -- Yours to you; a grown-up's to anyone who may open the Profile; under 18, or with no birthday, only to friends.
    cross join lateral (select p_user = me
                          or coalesce(p.birthday <= (now() at time zone 'America/Chicago')::date - interval '18 years', false)
                          or private.relation(me, p_user) = 'friends' as shown) links
    where p.user_id = p_user;
end;
$$;

revoke execute on function public.get_profile(uuid) from public, anon;
grant execute on function public.get_profile(uuid) to authenticated;
