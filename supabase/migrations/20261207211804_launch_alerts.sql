-- The Launch build's alerts (BP app docs/plans/notifications, ticket 03; Jesse's "yes to all" at Check-in 1,
-- 2026-12-07). Eight kinds, each a switch the app shows in Settings > Notifications, all on by default:
--   message          a Friend chat, or a group of friends
--   going_chat       a Going chat, the host's messages only (Q2)
--   group_chat       a Group's chat
--   friend_request   a friend request to you
--   friend_accepted  your friend request accepted
--   event_changed    an Event you're Going to moved, moved back or canceled (school-activities 06: once per change)
--   comment          a comment on your post, or one that names you with @
--   post_review      your post approved or turned down in Review (never by the instant check)
-- Hearts never alert, and nor does a held message or a stranger's first message (a request).
--
-- Six triggers each call private.push once per happening with its list of people. private.push makes one pg_net call
-- to send-push, which goes out after the writer's transaction commits; it never raises, and every trigger catches its
-- own failure, so the message, request, comment or post always goes through. send-push drops the people who turned
-- the kind off (push_people) and puts each person's app-icon number on the alert: unread chats, as Messages' dots
-- read them (get_chats' `lights`), plus friend requests not yet seen, as the Friends dot reads them (friends_dot).
-- The key private.push sends with can only send alerts: it is in Vault (`push_send_key`) and send-push's secrets
-- (PUSH_SEND_KEY), put there by hand, never in a file.
--
-- From earlier files, line for line but for the lines named:
--   get_chats from 20261104232336_group_chat.sql: its body moves into private.chats_of(p_me), so the app icon's count
--     is the one Messages reads. There, `in_chat` becomes in_chat_for (the same rule for any person, below), and a
--     person in the chat is findable and not blocked by p_me (findable alone asks it of the caller).
--   friends_dot from 20261122001141_start_a_group.sql: its request part is private.new_friend_requests, which the
--     app icon counts too.
--
-- Roll back: drop trigger chat_messages_alert on public.chat_messages, friend_requests_alert on
-- private.friend_requests, friendships_alert on private.friendships, club_events_change_alert and
-- club_events_review_alert on public.club_events, event_comments_alert on public.event_comments; drop the functions
-- made here; put back get_chats and friends_dot from the two files above; alter table public.town_profiles drop
-- column push_off. pg_net may stay.

create extension if not exists pg_net with schema extensions;

-- 1. The switches: the kinds a person turned off.
alter table public.town_profiles
  add column push_off text[] not null default '{}'
    constraint town_profiles_push_off_kinds check (push_off <@ array['message', 'going_chat', 'group_chat',
      'friend_request', 'friend_accepted', 'event_changed', 'comment', 'post_review']);

create function public.get_push_off()
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce((select t.push_off from public.town_profiles t where t.user_id = auth.uid()), '{}')
$$;

-- Turns one kind off or back on, on the caller's own row (made if it isn't there yet), and answers the kinds now off.
-- A kind not in the list above is refused by the column's check.
create function public.set_push_off(p_kind text, p_off boolean)
returns text[]
language sql
volatile
security definer
set search_path = ''
as $$
  insert into public.town_profiles as t (user_id, push_off)
  select auth.uid(), case when p_off then array[p_kind] else '{}' end
  where auth.uid() is not null
  on conflict (user_id) do update
    set push_off = case when p_off then array(select distinct k from unnest(t.push_off || p_kind) k order by k)
                        else array_remove(t.push_off, p_kind) end
  returning t.push_off
$$;

-- 2. Who is in a chat, for any person. private.in_chat asks it of the caller, and its helpers (going_chat_open's
-- sees_group_event, going_or_host, in_group) read auth.uid(); this spells the same three doors out for p_user, so an
-- alert and the app icon follow the chat's own rules. A change to one changes the other:
-- tests/launch_alerts.test.mjs holds them equal.
create function private.in_chat_for(p_chat uuid, p_user uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from private.chat_members m
                 join private.chats c on c.id = m.chat_id
                 where m.chat_id = p_chat and m.user_id = p_user and c.kind in ('direct', 'group')
                   and m.left_at is null and m.declined_at is null)
      or exists (select 1 from private.chats c
                 join public.club_events e on e.id = c.event_id
                 where c.id = p_chat and c.kind = 'going'
                   and e.status = 'approved' and e.kind = 'event'
                   and coalesce(e.end_at, (e.event_date + 1)::timestamp at time zone 'America/Chicago')
                       + interval '7 days' > now()
                   and (e.club_id is null or e.submitted_by = p_user or exists (
                          select 1 from public.clubs g
                          where g.id = e.club_id
                            and case when g.status = 'rejected' then g.submitted_by = p_user
                                     when g.status in ('approved', 'pending') then
                                       (g.status = 'approved' and not g.private)
                                       or g.submitted_by = p_user
                                       or exists (select 1 from public.club_members j
                                                  where j.club_id = g.id and j.user_id = p_user)
                                       or exists (select 1 from private.club_invites i
                                                  where i.club_id = g.id and i.user_id = p_user)
                                     else false end))
                   and exists (select 1 from auth.users u where u.id = p_user and not coalesce(u.is_anonymous, false))
                   and not private.chat_minor(p_user)
                   and (exists (select 1 from public.event_rsvps r where r.event_id = e.id and r.user_id = p_user)
                        or e.submitted_by = p_user)
                   and not exists (select 1 from private.chat_members m
                                   where m.chat_id = c.id and m.user_id = p_user and m.left_at is not null))
      or exists (select 1 from private.chats c
                 join public.clubs g on g.id = c.club_id
                 where c.id = p_chat and c.kind = 'club' and g.status = 'approved'
                   and exists (select 1 from auth.users u where u.id = p_user and not coalesce(u.is_anonymous, false))
                   and not private.chat_minor(p_user)
                   and exists (select 1 from public.club_members j where j.club_id = g.id and j.user_id = p_user)
                   and not exists (select 1 from private.chat_members m
                                   where m.chat_id = c.id and m.user_id = p_user and m.left_at is not null))
$$;

-- 3. One count for the app icon.
create function private.chats_of(p_me uuid)
returns table (chat_id uuid, kind text, name text, others jsonb, last_kind text, last_body text, last_mine boolean,
               last_sender text, last_at timestamptz, unread boolean, request boolean, waiting boolean,
               event jsonb, last_host boolean, is_host boolean, lights boolean, club_id uuid)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := p_me;
begin
  return query
    with mine as materialized (
      select m.chat_id, m.accepted_at, m.last_read_at as seen_to
      from private.chat_members m
      join private.chats c on c.id = m.chat_id
      where m.user_id = me and m.left_at is null and m.declined_at is null and c.kind in ('direct', 'group')
      union all
      select c.id, now(), greatest(m.last_read_at, r.created_at)
      from private.chats c
      join public.club_events e on e.id = c.event_id
      left join public.event_rsvps r on r.event_id = e.id and r.user_id = me
      left join private.chat_members m on m.chat_id = c.id and m.user_id = me
      where c.kind = 'going' and (r.user_id is not null or e.submitted_by = me) and private.in_chat_for(c.id, me)
      union all
      select c.id, now(), greatest(m.last_read_at, j.created_at)
      from private.chats c
      join public.club_members j on j.club_id = c.club_id and j.user_id = me
      left join private.chat_members m on m.chat_id = c.id and m.user_id = me
      where c.kind = 'club' and private.in_chat_for(c.id, me)
    ), cards as materialized (
      select k.id, k.card
      from private.event_cards(array(select c.event_id from mine x join private.chats c on c.id = x.chat_id
                                     where c.event_id is not null)) k
    )
    select c.id, c.kind, coalesce(g.name, c.name), o.others, l.kind, l.body, l.sender_id = me, l.sender, l.created_at,
           not req.request and l.sender_id <> me and l.created_at > coalesce(m.seen_to, '-infinity'),
           req.request,
           c.kind = 'direct' and not o.friends and o.other_accepted is null,
           k.card,
           coalesce(l.sender_id = e.submitted_by, false),
           coalesce(e.submitted_by = me, false),
           not req.request and
             case when c.kind = 'going'
                  then e.submitted_by is distinct from me and exists (
                         select 1 from public.chat_messages n
                         where n.chat_id = c.id and n.sender_id = e.submitted_by and n.hidden_at is null
                           and n.created_at > coalesce(m.seen_to, '-infinity')
                           and not private.blocked_between(me, n.sender_id))
                  else l.sender_id <> me and l.created_at > coalesce(m.seen_to, '-infinity') end,
           c.club_id
    from mine m
    join private.chats c on c.id = m.chat_id
    left join public.club_events e on e.id = c.event_id
    left join public.clubs g on g.id = c.club_id
    left join cards k on k.id = c.event_id
    cross join lateral (
      select coalesce(jsonb_agg(to_jsonb(r)), '[]'::jsonb) as others, max(x.accepted_at) as other_accepted,
             coalesce(bool_or(r.relation = 'friends'), false) as friends
      from private.chat_members x
      cross join lateral private.neighbor_row(me, x.user_id) r
      where c.kind in ('direct', 'group') and x.chat_id = c.id and x.user_id <> me and x.left_at is null
        and private.findable(x.user_id) and not private.blocked_between(me, x.user_id)
    ) o
    cross join lateral (
      select c.kind = 'direct' and m.accepted_at is null and not o.friends as request
    ) req
    join lateral (
      select n.kind, n.body, n.sender_id, n.created_at, btrim(p.display_name) as sender
      from public.chat_messages n
      left join public.town_profiles p on p.user_id = n.sender_id
      where n.chat_id = c.id and n.hidden_at is null
        and (n.sender_id = me or (not n.held and not private.blocked_between(me, n.sender_id)))
      order by n.created_at desc
      limit 1
    ) l on true
    where c.kind <> 'direct' or jsonb_array_length(o.others) = 1
    order by l.created_at desc;
end;
$$;

create or replace function public.get_chats()
returns table (chat_id uuid, kind text, name text, others jsonb, last_kind text, last_body text, last_mine boolean,
               last_sender text, last_at timestamptz, unread boolean, request boolean, waiting boolean,
               event jsonb, last_host boolean, is_host boolean, lights boolean, club_id uuid)
language sql
stable
security definer
set search_path = ''
as $$
  select * from private.chats_of(private.need_real())
$$;

-- Friend requests newer than p_me's last look at Friends: the Friends dot, and the app icon's count.
create function private.new_friend_requests(p_me uuid)
returns int
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)::int from private.friend_requests q
  where q.to_id = p_me and q.cancelled_at is null and q.deleted_at is null
    and q.created_at > coalesce((select s.seen_at from private.friends_seen s where s.user_id = p_me), '-infinity')
    and private.findable(q.from_id) and not private.blocked_between(p_me, q.from_id)
$$;

create or replace function public.friends_dot()
returns boolean
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
  seen timestamptz := coalesce((select s.seen_at from private.friends_seen s where s.user_id = me), '-infinity');
begin
  return private.new_friend_requests(me) > 0
  or exists (
    select 1 from private.club_invites i join public.clubs c on c.id = i.club_id
    where i.user_id = me and i.created_at > seen and c.status in ('approved', 'pending')
      and private.findable(i.invited_by)
      and not exists (select 1 from public.club_members m where m.club_id = i.club_id and m.user_id = me)
  );
end;
$$;

create function private.badge_of(p_user uuid)
returns int
language sql
stable
security definer
set search_path = ''
as $$
  select (select count(*)::int from private.chats_of(p_user) c where c.lights) + private.new_friend_requests(p_user)
$$;

-- The app's: the number it puts on its icon after reading Messages or Friends.
create function public.my_badge()
returns int
language sql
stable
security definer
set search_path = ''
as $$
  select private.badge_of(auth.uid()) where auth.uid() is not null
$$;

-- send-push's: of the people an alert is for, those who keep its kind on ('test' reaches everyone), each with the
-- number for their app icon (0 for someone with no phone to send to).
create function public.push_people(p_users uuid[], p_kind text)
returns table (user_id uuid, badge int)
language sql
stable
security definer
set search_path = ''
as $$
  select x.u, case when exists (select 1 from public.push_tokens k where k.user_id = x.u)
                   then private.badge_of(x.u) else 0 end
  from (select distinct u from unnest(p_users) u where u is not null) x
  left join public.town_profiles t on t.user_id = x.u
  where p_kind = 'test' or not coalesce(p_kind = any(t.push_off), false)
$$;

-- 4. The one way the database sends an alert: one call to send-push with the people's list, made after the writer's
-- transaction commits (pg_net). Also business-accounts 04's 5-minute job's. Never raises: a failure is a warning.
create function private.push(p_users uuid[], p_kind text, p_title text, p_body text, p_link text default null,
                             p_chat uuid default null, p_post uuid default null, p_thread text default null,
                             p_collapse text default null)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_users uuid[];
  v_key text;
begin
  v_users := array(select distinct u from unnest(p_users) u where u is not null);
  if cardinality(v_users) = 0 or nullif(btrim(p_body), '') is null then
    return;
  end if;
  select s.decrypted_secret into v_key from vault.decrypted_secrets s where s.name = 'push_send_key';
  if v_key is null then
    raise warning 'push: no push_send_key in Vault, % not sent', p_kind;
    return;
  end if;
  perform net.http_post(
    url := 'https://lxdgwhvqjqmqliobwjpi.supabase.co/functions/v1/send-push',
    body := jsonb_strip_nulls(jsonb_build_object('user_ids', v_users, 'kind', p_kind, 'title', nullif(p_title, ''),
                                                 'body', p_body, 'link', p_link, 'chat', p_chat, 'post', p_post,
                                                 'thread', p_thread, 'collapse', p_collapse)),
    headers := jsonb_build_object('Content-Type', 'application/json', 'Authorization', 'Bearer ' || v_key),
    timeout_milliseconds := 30000);
exception when others then
  raise warning 'push: % not sent: %', p_kind, sqlerrm;
end;
$$;

-- 5. Who hears a chat's message: whoever the chat admits but its sender, and nobody either side blocked.
create function private.chat_audience(p_chat uuid, p_sender uuid)
returns uuid[]
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(array_agg(w.id), '{}')
  from private.chats c
  cross join lateral (
    select m.user_id as id from private.chat_members m where m.chat_id = c.id
    union select r.user_id from public.event_rsvps r where r.event_id = c.event_id
    union select e.submitted_by from public.club_events e where e.id = c.event_id
    union select j.user_id from public.club_members j where j.club_id = c.club_id
  ) w
  where c.id = p_chat and w.id is not null and w.id <> p_sender
    and private.in_chat_for(c.id, w.id) and not private.blocked_between(w.id, p_sender)
$$;

create function private.alert_chat_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  c private.chats;
  v_name text;
  v_first text;
  v_said text;
  v_kind text := 'message';
  v_title text;
  v_host uuid;
begin
  if new.held or new.request or new.hidden_at is not null then
    return null;
  end if;
  select x.* into c from private.chats x where x.id = new.chat_id;
  v_name := (select btrim(p.display_name) from public.town_profiles p where p.user_id = new.sender_id);
  v_first := split_part(v_name, ' ', 1);
  -- "Hal: See you there", or "Hal sent a photo".
  v_said := case new.kind when 'text' then ': ' || new.body when 'photo' then ' sent a photo' else ' sent an Event' end;
  if c.kind = 'going' then
    select e.title, e.submitted_by into v_title, v_host from public.club_events e where e.id = c.event_id;
    if new.sender_id is distinct from v_host then
      return null;
    end if;
    v_kind := 'going_chat';
    v_said := v_name || v_said;
  elsif c.kind = 'club' then
    v_kind := 'group_chat';
    v_title := (select g.name from public.clubs g where g.id = c.club_id);
    v_said := v_first || v_said;
  elsif c.name is not null then
    v_title := c.name;
    v_said := v_first || v_said;
  else
    -- A friend, or a group of friends with no name: the sender's name on top, as Messages' row reads.
    v_title := v_name;
    v_said := case new.kind when 'text' then new.body when 'photo' then 'Sent a photo' else 'Sent an Event' end;
  end if;
  perform private.push(private.chat_audience(new.chat_id, new.sender_id), v_kind, v_title, v_said,
                       p_chat := new.chat_id, p_thread := new.chat_id::text);
  return null;
exception when others then
  raise warning 'alert_chat_message: %', sqlerrm;
  return null;
end;
$$;
create trigger chat_messages_alert after insert on public.chat_messages
  for each row execute function private.alert_chat_message();

-- 6. A friend request (a re-send is an update, so no second alert), and one accepted, to whoever asked first.
create function private.alert_friend_request()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.push(array[new.to_id], 'friend_request', null,
    (select btrim(p.display_name) from public.town_profiles p where p.user_id = new.from_id)
      || ' sent you a friend request.',
    'https://blockpartymn.com/n/' || new.from_id);
  return null;
exception when others then
  raise warning 'alert_friend_request: %', sqlerrm;
  return null;
end;
$$;
create trigger friend_requests_alert after insert on private.friend_requests
  for each row execute function private.alert_friend_request();

create function private.alert_friend_accepted()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_them uuid;
begin
  v_them := case when new.a = new.requested_by then new.b else new.a end;
  perform private.push(array[new.requested_by], 'friend_accepted', null,
    (select btrim(p.display_name) from public.town_profiles p where p.user_id = v_them)
      || ' accepted your friend request.',
    'https://blockpartymn.com/n/' || v_them);
  return null;
exception when others then
  raise warning 'alert_friend_accepted: %', sqlerrm;
  return null;
end;
$$;
create trigger friendships_alert after insert on private.friendships
  for each row execute function private.alert_friend_accepted();

-- 7. An Event you're Going to: canceled, moved, or moved back (note_moved, the BEFORE trigger, sets moved_at, so
-- UPDATE OF can't see it). Once per change: moved_at changes once per move. A mark cleared with nothing moved (a
-- cleanup) tells nobody. One collapse id per Event, so the newest change replaces the last on the phone.
-- "Sat, Dec 12 · 7 PM"; the day alone when the start doesn't read ("TBA").
create function private.when_words(p_date date, p_start text)
returns text
language sql
immutable
set search_path = ''
as $$
  select to_char(p_date, 'Dy, Mon FMDD')
         || coalesce(' · ' || replace(to_char(make_time(m / 60, m % 60, 0), 'FMHH12:MI AM'), ':00 ', ' '), '')
  from (select private.start_minutes(p_start) as m) t
$$;

create function private.alert_event_changed()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_when boolean;
  v_place boolean;
  v_to text;
  v_words text;
begin
  if new.status <> 'approved' or new.kind <> 'event'
     or new.event_date < (now() at time zone 'America/Chicago')::date then
    return null;
  end if;
  v_when := new.event_date is distinct from old.event_date
            or private.start_minutes(new.start_time) is distinct from private.start_minutes(old.start_time);
  v_place := nullif(btrim(new.location), '') is not null and nullif(btrim(old.location), '') is not null
    and not private.same_place(
      jsonb_build_object('location', old.location, 'place_entry_id', old.place_entry_id, 'lat', old.lat,
                         'lng', old.lng, 'game', old.sport is not null and cardinality(old.team_ids) = 2),
      jsonb_build_object('location', new.location, 'place_entry_id', new.place_entry_id, 'lat', new.lat,
                         'lng', new.lng, 'game', new.sport is not null and cardinality(new.team_ids) = 2));
  -- "Sat, Dec 12 · 7 PM", "Sat, Dec 12 · 7 PM at Sartell High School" or "Sartell High School", as the bell's row.
  v_to := concat_ws(' at ', case when v_when or not v_place then private.when_words(new.event_date, new.start_time) end,
                    case when v_place then btrim(new.location) end);
  v_words := case when old.cancelled_at is null and new.cancelled_at is not null then new.title || ' is canceled.'
                  when new.cancelled_at is not null then null
                  when new.moved_at is not null then new.title || ' moved to ' || v_to || '.'
                  when v_when or v_place then new.title || ' is back to ' || v_to || '.' end;
  perform private.push(array(select r.user_id from public.event_rsvps r
                             where r.event_id = new.id and r.user_id is distinct from auth.uid()),
                       'event_changed', null, v_words, 'https://blockpartymn.com/e/' || new.id,
                       p_collapse := 'event-' || new.id);
  return null;
exception when others then
  raise warning 'alert_event_changed: %', sqlerrm;
  return null;
end;
$$;
create trigger club_events_change_alert after update on public.club_events
  for each row when (new.moved_at is distinct from old.moved_at
                     or (old.cancelled_at is null and new.cancelled_at is not null))
  execute function private.alert_event_changed();

-- 8. A post decided in Review, by an admin: the instant check (send-push's service key) is no admin, so a post it
-- approves sends nothing.
create function private.alert_post_review()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() or new.submitted_by = auth.uid() then
    return null;
  end if;
  perform private.push(array[new.submitted_by], 'post_review', null,
                       case new.status when 'approved' then 'Your post is live.' else 'Your post wasn''t approved.' end,
                       p_post := new.id);
  return null;
exception when others then
  raise warning 'alert_post_review: %', sqlerrm;
  return null;
end;
$$;
create trigger club_events_review_alert after update of status on public.club_events
  for each row when (old.status = 'pending' and new.status in ('approved', 'rejected') and new.kind = 'post')
  execute function private.alert_post_review();

-- 9. A comment once the check shows it (a comment is always written pending: "own comments insert"), to the poster
-- and to the people it names with @. The bell's filters (get_my_comment_notices): never the writer, nobody either
-- side of the writer or the poster blocked, nobody who muted either, nobody who said Not interested to or reported
-- the post, and only someone who can still see it (Friends-only stays with friends; a Group's with who sees its
-- members, as "read events" says).
create function private.comment_readers(p_comment uuid, p_people uuid[])
returns uuid[]
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(array_agg(distinct r), '{}')
  from unnest(p_people) r
  join public.event_comments c on c.id = p_comment
  join public.club_events e on e.id = c.event_id
  where r is not null and r <> c.user_id
    and e.kind = 'post' and e.status = 'approved'
    and not private.blocked_between(r, c.user_id) and not private.blocked_between(r, e.submitted_by)
    and (not e.friends_only or r = e.submitted_by
         or exists (select 1 from private.friendships f
                    where f.a = least(r, e.submitted_by) and f.b = greatest(r, e.submitted_by)))
    and (e.club_id is null or r = e.submitted_by
         or exists (select 1 from public.clubs g where g.id = e.club_id and g.status = 'approved' and not g.private)
         or exists (select 1 from public.club_members j where j.club_id = e.club_id and j.user_id = r))
    and not exists (select 1 from public.feed_mutes m
                    where m.user_id = r and m.host in (c.user_id::text, e.submitted_by::text))
    and not exists (select 1 from public.feed_actions a
                    where a.user_id = r and a.item_id = e.id and a.action in ('not_interested', 'reported'))
$$;

create function private.alert_comment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poster uuid;
  v_name text;
begin
  v_poster := (select e.submitted_by from public.club_events e where e.id = new.event_id);
  v_name := (select btrim(p.display_name) from public.town_profiles p where p.user_id = new.user_id);
  perform private.push(private.comment_readers(new.id, array[v_poster]), 'comment', null,
                       v_name || ' commented: "' || new.body || '"', p_post := new.event_id,
                       p_thread := new.event_id::text);
  perform private.push(private.comment_readers(new.id, array(
                         select u.id from jsonb_array_elements(coalesce(new.at_names, '[]')) x
                         join auth.users u on u.id::text = x->>'id'
                         where x->>'kind' = 'user' and u.id is distinct from v_poster)),
                       'comment', null, v_name || ' replied to you: "' || new.body || '"', p_post := new.event_id,
                       p_thread := new.event_id::text);
  return null;
exception when others then
  raise warning 'alert_comment: %', sqlerrm;
  return null;
end;
$$;
create trigger event_comments_alert after update of status on public.event_comments
  for each row when (old.status is distinct from 'shown' and new.status = 'shown')
  execute function private.alert_comment();

-- Who runs what: the app its three, send-push its one, nobody the rest.
revoke all on function public.get_push_off(), public.set_push_off(text, boolean), public.my_badge() from public, anon;
grant execute on function public.get_push_off(), public.set_push_off(text, boolean), public.my_badge() to authenticated;
revoke all on function public.push_people(uuid[], text) from public, anon, authenticated;
grant execute on function public.push_people(uuid[], text) to service_role;
revoke all on function private.in_chat_for(uuid, uuid), private.chats_of(uuid), private.new_friend_requests(uuid),
  private.badge_of(uuid), private.push(uuid[], text, text, text, text, uuid, uuid, text, text),
  private.chat_audience(uuid, uuid), private.when_words(date, text), private.comment_readers(uuid, uuid[])
  from public, anon, authenticated;
