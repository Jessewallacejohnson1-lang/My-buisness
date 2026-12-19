-- Round 2 of Start a group (BP app docs/plans/start-a-group, ticket 11; Jesse's yes 2026-12-16): a Group keeps the
-- About and up to two Kinds it starts with, both checks read them, and its page can show when it started and who was
-- invited. Each function below is copied from its newest migration on origin/main, named above it, then changed.
--   1. clubs.kind2, the second Kind. kind stays the first, so every reader of kind works as before.
--   2. start_group takes p_kind2 and p_about, both null unless sent, so an older app's call works as before. About
--      follows edit_group's rule; a second Kind like the first is none, and a lone second Kind is the first.
--   3. edit_group takes p_kind2 (null unless sent: an older app's save clears a second Kind, accepted as no Group has
--      one yet) and sends it to the check; apply_group_edit keeps kind2 when an edit carries none.
--   4. get_groups also returns kind2, and created: when a neighbour started it (null for a seeded Group).
--   5. get_group_faces also gives 'invited' (up to 6 invited who have not joined, oldest first; the Admin's alone) and
--      'admin' (the Admin's id; null for a seeded Group).

-- 1.
alter table public.clubs add column if not exists kind2 text;
alter table public.clubs add constraint clubs_kind2_check
  check (kind2 is null or (kind is not null and char_length(kind2) <= 30 and kind2 <> kind));

-- 2. start_group from 20261124042247_older_group_faults.sql. Dropped first: two versions leave PostgREST unable to
-- choose, and an older app's call would fail.
drop function public.start_group(uuid, text, text, text, boolean);
create function public.start_group(p_id uuid, p_name text, p_kind text default null, p_photo text default null,
                                   p_private boolean default false, p_kind2 text default null, p_about text default null)
returns uuid
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
  v_name text := regexp_replace(btrim(coalesce(p_name, '')), '\s+', ' ', 'g');
  v_kind text := nullif(btrim(coalesce(p_kind, '')), '');
  v_kind2 text := nullif(btrim(coalesce(p_kind2, '')), '');
  v_about text := nullif(btrim(coalesce(p_about, '')), '');
begin
  if char_length(v_name) not between 3 and 60 or v_name !~ '[[:alpha:]]' then
    raise exception 'a name of 3 to 60 letters' using errcode = '22023';
  end if;
  if char_length(v_kind) > 30 or char_length(v_kind2) > 30 then
    raise exception 'a kind of at most 30 letters' using errcode = '22023';
  end if;
  -- A second Kind like the first is none; a lone second Kind is the first.
  if lower(v_kind2) = lower(v_kind) then
    v_kind2 := null;
  elsif v_kind is null then
    v_kind := v_kind2;
    v_kind2 := null;
  end if;
  if char_length(v_about) > 1000 then
    raise exception 'an About of at most 1000 letters' using errcode = '22023';
  end if;
  if p_photo is not null and p_photo <> 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/event-images/'
                                       || me::text || '/group-' || p_id::text || '.jpg' then
    raise exception 'the photo must be your own upload for this group' using errcode = '22023';
  end if;
  -- There already: a name with no file behind it fails its checks, waits for Review, and could be filled after a yes.
  if p_photo is not null and not exists (
    select 1 from storage.objects o
    where o.bucket_id = 'event-images' and o.name = me::text || '/group-' || p_id::text || '.jpg') then
    raise exception 'the photo must be your own upload for this group' using errcode = '22023';
  end if;
  perform pg_advisory_xact_lock(hashtextextended('start_group:' || me::text, 0));
  if (select count(*) from public.clubs where submitted_by = me and created_at > now() - interval '24 hours') >= 3 then
    raise exception '3 new groups a day' using errcode = 'P0001', hint = 'limit';
  end if;
  insert into public.clubs (id, name, kind, kind2, description, image_url, status, submitted_by, private)
  values (p_id, v_name, v_kind, v_kind2, v_about, p_photo, 'pending', me,
          coalesce(p_private, false) or private.chat_minor(me));
  insert into public.club_members (club_id, user_id) values (p_id, me);
  return p_id;
end;
$$;
revoke execute on function public.start_group(uuid, text, text, text, boolean, text, text) from public, anon;
grant execute on function public.start_group(uuid, text, text, text, boolean, text, text) to authenticated;

-- 3. edit_group from 20261124042247_older_group_faults.sql. Dropped first: an older app's 8 values would match both.
drop function public.edit_group(uuid, text, text, text, text, boolean, text, uuid[]);
create function public.edit_group(p_club uuid, p_name text, p_kind text, p_about text, p_photo text,
                                  p_private boolean, p_events_by text, p_editors uuid[] default null,
                                  p_kind2 text default null)
returns boolean
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
  c public.clubs;
  v_name text := regexp_replace(btrim(coalesce(p_name, '')), '\s+', ' ', 'g');
  v_kind text := nullif(btrim(coalesce(p_kind, '')), '');
  v_kind2 text := nullif(btrim(coalesce(p_kind2, '')), '');
  v_about text := nullif(btrim(coalesce(p_about, '')), '');
  v_photo text;
  v_again boolean := false;
  v_old jsonb;
  v_edit jsonb;
  v_drop jsonb;
begin
  if not private.runs_group(p_club, me) then
    raise exception 'only the Admin edits' using errcode = '42501';
  end if;
  if p_name is not null and (char_length(v_name) not between 3 and 60 or v_name !~ '[[:alpha:]]') then
    raise exception 'a name of 3 to 60 letters' using errcode = '22023';
  end if;
  if char_length(v_kind) > 30 or char_length(v_kind2) > 30 then
    raise exception 'a kind of at most 30 letters' using errcode = '22023';
  end if;
  -- As start_group: cleaned before the edit is built, so the check never gets one the table would refuse.
  if lower(v_kind2) = lower(v_kind) then
    v_kind2 := null;
  elsif v_kind is null then
    v_kind := v_kind2;
    v_kind2 := null;
  end if;
  if char_length(v_about) > 1000 then
    raise exception 'an About of at most 1000 letters' using errcode = '22023';
  end if;
  if p_photo is not null and p_photo !~ ('^https://lxdgwhvqjqmqliobwjpi\.supabase\.co/storage/v1/object/public/event-images/'
                                         || me::text || '/group-' || p_club::text || '-[a-z0-9]{1,36}\.jpg$') then
    raise exception 'the photo must be your own new upload for this group' using errcode = '22023';
  end if;
  if p_events_by is null or p_events_by not in ('admin', 'picked', 'members') then
    raise exception 'who adds events: admin, picked or members' using errcode = '22023';
  end if;
  select * into c from public.clubs where id = p_club for update;
  -- No name: nothing the checks read was touched, so an edit that waits or is being checked goes on.
  if p_name is not null then
    select w.edit into v_old from private.group_edits w where w.club_id = p_club;
    v_photo := case when p_photo is distinct from c.image_url then p_photo end;
    v_edit := case when v_name is distinct from c.name or v_kind is distinct from c.kind
                        or v_kind2 is distinct from c.kind2
                        or v_about is distinct from c.description or v_photo is not null
                   then jsonb_build_object('name', v_name, 'kind', v_kind, 'kind2', v_kind2, 'about', v_about)
                        || case when v_photo is null then '{}' else jsonb_build_object('photo', v_photo) end end;
    -- A photo a check has read is that check's, which shows it or takes it down. The same edit sent again while it is
    -- checked is that edit; any other needs a new upload.
    if exists (select 1 from private.group_edit_checks k where k.club_id = p_club and k.edit->>'photo' = v_photo) then
      v_again := exists (select 1 from private.group_edit_checks k
                         where k.club_id = p_club and k.current and k.edit - 'drop' = v_edit);
      if not v_again then
        raise exception 'the photo must be your own new upload for this group' using errcode = '22023';
      end if;
    end if;
    if not v_again then
      update private.group_edit_checks set current = false where club_id = p_club and current;
    end if;
    -- The photo of an edit still waiting, which this one replaces: nothing will show it.
    v_drop := coalesce(v_old->'drop', '[]'::jsonb)
              || case when v_old ? 'photo' then jsonb_build_array(v_old->'photo') else '[]'::jsonb end;
    if v_photo is not null then
      v_drop := v_drop - v_photo;
    end if;
    if v_again then
      v_edit := null;
    end if;
    if v_drop <> '[]'::jsonb then
      v_edit := coalesce(v_edit, '{}'::jsonb) || jsonb_build_object('drop', v_drop);
    end if;
    if v_edit is null then
      delete from private.group_edits where club_id = p_club;
    else
      insert into private.group_edits (club_id, edit) values (p_club, v_edit)
      on conflict (club_id) do update set edit = excluded.edit;
    end if;
  end if;
  update public.clubs
  set private = coalesce(p_private, false) or private.group_held(p_club),
      events_by = p_events_by
  where id = p_club;
  -- No list (the app couldn't read the members): the picks stay as they were.
  if p_editors is not null then
    delete from private.club_editors where club_id = p_club;
    insert into private.club_editors (club_id, user_id)
    select p_club, m.user_id from public.club_members m
    where m.club_id = p_club and m.user_id = any (p_editors) and m.user_id <> me;
  end if;
  return v_edit is not null or v_again;
end;
$$;
revoke execute on function public.edit_group(uuid, text, text, text, text, boolean, text, uuid[], text) from public, anon;
grant execute on function public.edit_group(uuid, text, text, text, text, boolean, text, uuid[], text) to authenticated;

-- apply_group_edit from 20261122174712_admin_and_edit_group.sql. Its grants stay.
create or replace function public.apply_group_edit(p_club uuid, p_user uuid, p_edit jsonb)
returns boolean
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  -- As edit_group locks, the Group first: a save and an older check's yes can't pass each other.
  perform 1 from public.clubs where id = p_club for update;
  update private.group_edit_checks set current = false
  where id = (p_edit->>'check')::bigint and club_id = p_club and user_id = p_user and current;
  if not found then
    return false;
  end if;
  update public.clubs
  -- An edit saved before round 2 has no kind2: the second Kind stays.
  set name = p_edit->>'name', kind = p_edit->>'kind',
      kind2 = case when p_edit ? 'kind2' then p_edit->>'kind2' else kind2 end, description = p_edit->>'about',
      image_url = coalesce(p_edit->>'photo', image_url)
  where id = p_club and private.runs_group(p_club, p_user) and p_edit ? 'name';
  return found;
end;
$$;

-- 4. get_groups from 20261122174712_admin_and_edit_group.sql.
drop function public.get_groups();
create function public.get_groups()
returns table (
  id uuid,
  name text,
  kind text,
  schedule text,
  location text,
  about text,
  page_url text,
  photos jsonb,
  logo jsonb,
  meetings jsonb,
  member_count int,
  joined boolean,
  status text,
  invited_by text,
  image_url text,
  private boolean,
  asked boolean,
  requests int,
  events_by text,
  always_private boolean,
  kind2 text,
  created timestamptz
)
language sql
stable
security definer
set search_path = ''
as $$
  select g.id, g.name, g.kind,
         case when g.open then g.schedule end, case when g.open then g.location end,
         g.description, g.page_url, g.photos, g.logo,
         case when g.open then g.meetings else '[]'::jsonb end,
         g.member_count, g.joined, g.status, g.invited_by, g.image_url, g.private, g.asked, g.requests, g.events_by,
         g.always_private, g.kind2, g.created
  from (
    select c.id, c.name, c.kind, c.schedule, c.location, c.description, c.page_url, c.private,
           not c.private or private.inside_group(c.id) as open,
           coalesce(
             (select jsonb_agg(jsonb_build_object('url', p.url, 'kind', 'photo', 'credit', p.credit,
                                                  'site', p.source_url) order by p.position)
                from public.place_photos p
               where p.entry_id = c.entry_id and p.status = 'live' and p.kind = 'photo'),
             case when place.pic->>'kind' = 'photo' then jsonb_build_array(place.pic) end,
             case when c.image_url is not null then jsonb_build_array(jsonb_build_object('url', c.image_url, 'kind', 'photo')) end,
             '[]'::jsonb) as photos,
           coalesce(
             (select jsonb_build_object('url', p.url, 'kind', 'logo', 'hue', p.hue)
                from public.place_photos p
               where p.entry_id = c.entry_id and p.status = 'live' and p.kind = 'logo'
               order by p.position limit 1),
             case when place.pic->>'kind' = 'logo' then place.pic end) as logo,
           private.coming_up(case when c.calendar is null then public.group_meetings(c.meets, today.d, 10)
                                  else c.calendar end, now()) as meetings,
           private.member_count(c.id) as member_count,
           auth.uid() is not null
             and exists (select 1 from public.club_members m where m.club_id = c.id and m.user_id = auth.uid())
             as joined,
           c.status,
           case when c.status <> 'rejected' then private.invited_by(c.id) end as invited_by,
           c.image_url,
           exists (select 1 from private.club_requests q where q.club_id = c.id and q.user_id = auth.uid()
                   and q.answer is distinct from 'yes') as asked,
           case when c.submitted_by = auth.uid() then
             (select count(*)::int from private.club_requests q
               where q.club_id = c.id and q.answer is null and private.findable(q.user_id)) end as requests,
           c.events_by,
           coalesce(c.submitted_by = auth.uid() and private.group_held(c.id), false) as always_private,
           c.kind2,
           case when c.submitted_by is not null then c.created_at end as created
    from public.clubs c
    cross join (select (now() at time zone 'America/Chicago')::date as d) today
    left join lateral (select public.place_picture(c.place_entry_id) as pic) place on true
    where c.status <> 'closed'
      and (c.status = 'approved'
       or (auth.uid() is not null
           and (c.submitted_by = auth.uid() or (c.status = 'pending' and private.sees_group(c.id)))))
  ) g
  order by g.member_count desc, (g.photos <> '[]'::jsonb) desc, (g.logo is not null) desc, g.name
$$;
grant execute on function public.get_groups() to anon, authenticated;

-- 5. get_group_faces from 20261212074613_group_faces.sql. Its grants stay.
create or replace function public.get_group_faces(p_club uuid, p_day date default null, p_time text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
  v_next jsonb;
  v_admin uuid := (select c.submitted_by from public.clubs c where c.id = p_club);
begin
  if not (exists (select 1 from public.club_members m where m.club_id = p_club and m.user_id = me)
          or exists (select 1 from public.clubs c where c.id = p_club and c.submitted_by = me)) then
    return null;
  end if;
  with seen as (
    select m.user_id, m.created_at
    from public.club_members m
    where m.club_id = p_club and private.findable(m.user_id) and not private.blocked_between(me, m.user_id)
  ), added as (
    select a.user_id, a.at, private.relation(me, a.user_id) = 'friends' as friend
    from private.group_adds a
    join seen s on s.user_id = a.user_id
    where a.club_id = p_club and a.day = p_day and a.time = coalesce(p_time, '')
  )
  select jsonb_build_object(
    'next', coalesce((select jsonb_agg(f.face) from (
               select jsonb_build_object('user_id', r.user_id, 'display_name', r.display_name,
                                         'avatar_url', r.avatar_url) as face
               from added a cross join lateral private.neighbor_row(me, a.user_id) r
               order by a.friend desc, a.at limit 4) f), '[]'::jsonb),
    'next_count', (select count(*) from added))
  into v_next;
  return v_next || jsonb_build_object(
    'members', coalesce((select jsonb_agg(f.face) from (
                  select jsonb_build_object('user_id', r.user_id, 'display_name', r.display_name,
                                            'avatar_url', r.avatar_url) as face
                  from public.club_members m
                  cross join lateral private.neighbor_row(me, m.user_id) r
                  where m.club_id = p_club and private.findable(m.user_id) and not private.blocked_between(me, m.user_id)
                  order by r.relation = 'friends' desc, m.created_at, m.user_id limit 6) f), '[]'::jsonb),
    'chat', coalesce((select jsonb_agg(f.face) from (
               select jsonb_build_object('user_id', r.user_id, 'display_name', r.display_name,
                                         'avatar_url', r.avatar_url) as face
               from (select y.sender_id, max(y.created_at) as last
                     from (select x.sender_id, x.created_at
                           from public.chat_messages x
                           join private.chats c on c.id = x.chat_id and c.club_id = p_club
                           where x.hidden_at is null and not x.held and x.sender_id <> me
                           order by x.created_at desc limit 50) y
                     group by y.sender_id) w
               join public.club_members m on m.club_id = p_club and m.user_id = w.sender_id
               cross join lateral private.neighbor_row(me, w.sender_id) r
               where private.findable(w.sender_id) and not private.blocked_between(me, w.sender_id)
               order by w.last desc limit 3) f), '[]'::jsonb),
    'friends_in', coalesce((select jsonb_agg(m.user_id) from public.club_members m
                            where m.club_id = p_club and m.user_id <> me
                              and private.relation(me, m.user_id) = 'friends'), '[]'::jsonb),
    -- Up to 6 invited who have not joined, oldest invite first: the Admin's alone.
    'invited', case when v_admin = me then coalesce((select jsonb_agg(f.face) from (
                  select jsonb_build_object('user_id', r.user_id, 'display_name', r.display_name,
                                            'avatar_url', r.avatar_url) as face
                  from private.club_invites i
                  cross join lateral private.neighbor_row(me, i.user_id) r
                  where i.club_id = p_club and private.findable(i.user_id) and not private.blocked_between(me, i.user_id)
                    and not exists (select 1 from public.club_members m where m.club_id = p_club and m.user_id = i.user_id)
                  order by i.created_at, i.user_id limit 6) f), '[]'::jsonb) else '[]'::jsonb end,
    'admin', v_admin);
end;
$$;
