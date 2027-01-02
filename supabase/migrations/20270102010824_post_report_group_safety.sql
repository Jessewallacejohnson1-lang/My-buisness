-- Four safety gaps the January data audit found (BP app docs/plans/data-audit-2027-01, ticket 06; Jesse's yes,
-- 2027-01-01: "All three").
--   1. The instant check read a list of fields a neighbour may not set, and newer columns were missing from it (price,
--      share_card_url, meet_teams, school_visit, signup_by, length, difficulty). Now it names what the app sends, and any
--      other field with something in it is refused, so the next new column is covered by itself.
--   2. An open Group's member rows are read by their own account only; the app asks get_group_faces and get_group_members.
--   3. An account sends 20 reports a day at most, all four kinds together. Only who and which day is kept, never what.
--   4. In an open Group, a member under 18 (or with no birthday) is named to an adult only when they are friends.

-- 1. The instant check
create or replace function public.claim_submit(p_event uuid, p_user uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  -- What the app sends, what a trigger writes (no_place), and what the checks below read one by one. Everything else on
  -- the row must be empty.
  v_sent constant text[] := array['id', 'submitted_by', 'status', 'created_at', 'kind', 'title', 'description', 'category',
    'event_date', 'start_time', 'end_at', 'all_day', 'location', 'more_places', 'no_place', 'for_gender', 'ages',
    'image_url', 'image_aspect', 'more_photos', 'tagged', 'at_names', 'friends_only', 'club_id', 'as_place', 'as_page',
    'series_id', 'interests', 'collab_entry_ids'];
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
  -- backlog 100: a date of a series is the same Event as its other checked dates (title, poster), on a day none of them
  -- has, 93 checked dates at most (every day for 3 months); any other row with that link is refused, whatever the count.
  if v_series is not null
     and (exists (select 1 from public.club_events s
                  where s.series_id = v_series and s.id <> p_event and s.checked_at is not null
                    and (s.event_date = v_day or s.title <> v_title or s.submitted_by <> p_user
                         or s.as_place is distinct from v_place or s.as_page is distinct from v_page))
          or (select count(*) from public.club_events s where s.series_id = v_series and s.checked_at is not null) >= 93) then
    return false;
  end if;
  -- The day's 10 count a series once: a date whose series already counted today never pushes it over.
  if (select count(distinct coalesce(series_id, id)) from public.club_events
      where checked_at > now() - interval '24 hours'
        and case when v_place is not null then as_place = v_place
                 when v_page is not null then as_page = v_page
                 else submitted_by = p_user and as_place is null and as_page is null end) >= 10
     and not exists (select 1 from public.club_events s
                     where s.series_id = v_series and s.checked_at > now() - interval '24 hours') then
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
      and coalesce(cardinality(e.interests), 0) = 0 and coalesce(cardinality(e.collab_entry_ids), 0) = 0
      and not exists (select 1 from jsonb_each(to_jsonb(e) - v_sent) f where f.value not in ('null'::jsonb, 'false'::jsonb))
    returning 1
  )
  select exists (select 1 from c) into v_claimed;
  return v_claimed;
end
$$;

-- 2. Who is in a Group
alter policy "read memberships" on public.club_members to authenticated using (user_id = (select auth.uid()));

-- 3. Reports
create table private.report_counts (
  user_id uuid not null references auth.users (id) on delete cascade,
  day date not null default private.town_today(),
  reports int not null default 1,
  primary key (user_id, day)
);
alter table private.report_counts enable row level security;
revoke all on private.report_counts from public, anon, authenticated;

-- A refused report rolls its own count back, so the count stays at 20.
create function private.count_report(p_user uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  used int;
begin
  insert into private.report_counts as c (user_id) values (p_user)
  on conflict (user_id, day) do update set reports = c.reports + 1
  returning c.reports into used;
  if used > 20 then
    raise exception 'report_limit';
  end if;
end;
$$;
revoke execute on function private.count_report(uuid) from public, anon, authenticated;

create or replace function public.report_event(p_event uuid, p_reason text, p_note text default null)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_posted boolean;
  v_note text := nullif(btrim(left(btrim(p_note), 150)), '');
begin
  if auth.uid() is null then raise exception 'sign in first'; end if;
  perform private.count_report(auth.uid());
  select e.submitted_by is not null and e.rechecked_at is null into v_posted
  from public.club_events e where e.id = p_event and e.status = 'approved';
  if not found then raise exception 'no such event'; end if;
  if p_reason <> 'wrong_info'
     or coalesce((select u.is_anonymous from auth.users u where u.id = auth.uid()), true)
     or (select count(*) from public.reports r where r.event_id = p_event and r.note is not null) >= 3 then
    v_note := null;
  end if;
  insert into public.reports (event_id, reason, note) values (p_event, p_reason, v_note);
  if p_reason not in ('wrong_info', 'wrong_photo') then
    insert into public.feed_actions (user_id, item_id, action) values (auth.uid(), p_event, 'reported');
  end if;
  return v_posted and p_reason not in ('wrong_info', 'wrong_photo')
         and not coalesce((select u.is_anonymous from auth.users u where u.id = auth.uid()), true);
end
$$;

create or replace function public.report_person(p_user uuid, p_reason text)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
begin
  perform private.count_report(me);
  if p_user is null or p_user = me or not exists (select 1 from public.town_profiles p where p.user_id = p_user) then
    raise exception 'person_not_found' using errcode = '42501';
  end if;
  insert into private.person_reports (person_id, name, avatar_url, bio, reason)
  select p.user_id, btrim(p.display_name), p.avatar_url, nullif(btrim(p.bio), ''), p_reason
  from public.town_profiles p
  where p.user_id = p_user;
end;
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
  perform private.count_report(me);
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

create or replace function public.report_chat_message(p_message uuid, p_reason text)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
  v public.chat_messages;
begin
  perform private.count_report(me);
  select m.* into v from public.chat_messages m
  where m.id = p_message and m.sender_id <> me and private.sees_message(m.chat_id, m.sender_id, m.held, m.hidden_at);
  if v.id is null then
    raise exception 'chat_not_member' using errcode = '42501';
  end if;
  insert into private.chat_reports (message_id, sender_name, kind, body, photo_path, event_title, reason)
  select v.id, (select btrim(p.display_name) from public.town_profiles p where p.user_id = v.sender_id),
         v.kind, v.body, v.photo_path, (select e.title from public.club_events e where e.id = v.event_id), p_reason;
end;
$$;

-- 4. Members under 18 in an open Group
-- `p_me` may see `p_user` named there: a friend, someone 18 or over by birthday, or, for a viewer under 18 themself,
-- anyone. A viewer with no birthday counts as an adult here, so leaving it out opens nothing.
create function private.names_member(p_me uuid, p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select private.relation(p_me, p_user) = 'friends'
      or not private.chat_minor(p_user)
      or exists (select 1 from public.town_profiles p where p.user_id = p_me and p.birthday is not null
                 and private.chat_minor(p_me))
$$;
revoke execute on function private.names_member(uuid, uuid) from public, anon, authenticated;

create or replace function public.get_groups()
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
  created timestamptz,
  faces jsonb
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
         g.always_private, g.kind2, g.created, g.faces
  from (
    select c.id, c.name, c.kind, c.schedule, c.location, c.description, c.page_url, c.private,
           not c.private or private.inside_group(c.id) as open,
           coalesce(
             (select jsonb_agg(jsonb_build_object('url', p.url, 'kind', 'photo', 'credit', p.credit,
                                                  'site', p.source_url, 'w', p.width, 'h', p.height)
                              order by p.position)
                from public.place_photos p
               where p.entry_id = c.entry_id and p.status = 'live' and p.kind = 'photo'),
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
           case when c.submitted_by is not null then c.created_at end as created,
           -- Up to 3 members for the card, friends first, then the newest in: to a real account only, and for a
           -- private Group only to those inside it. Each is findable (never the caller, nobody blocked either way).
           case when auth.uid() is not null and public.is_real_account()
                     and (not c.private or private.inside_group(c.id)) then
             coalesce((select jsonb_agg(jsonb_build_object('user_id', r.user_id, 'display_name', r.display_name,
                                                           'avatar_url', r.avatar_url, 'friend', w.friend)
                                        order by w.friend desc, w.at desc)
                         from (select m.user_id, m.created_at as at,
                                      private.relation(auth.uid(), m.user_id) = 'friends' as friend
                                 from public.club_members m
                                where m.club_id = c.id and private.findable(m.user_id)
                                  and (c.private or private.names_member(auth.uid(), m.user_id))
                                order by 3 desc, m.created_at desc, m.user_id
                                limit 3) w
                         cross join lateral private.neighbor_row(auth.uid(), w.user_id) r), '[]'::jsonb)
             else '[]'::jsonb end as faces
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
  v_private boolean := (select c.private from public.clubs c where c.id = p_club);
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
               where v_private or private.names_member(me, a.user_id)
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
                    and (v_private or private.names_member(me, m.user_id))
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
                 and (v_private or private.names_member(me, w.sender_id))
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
