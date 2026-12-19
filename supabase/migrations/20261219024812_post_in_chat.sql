-- Send a post to friends in a chat (BP app backlog 73; Jesse: "yes to all" at Check-in 1, 2026-12-18, mock
-- https://claude.ai/artifact/R8NH9S5BoD9d124bpkfQQG). A chat message may carry a neighbour's post, as it carries an
-- Event: the post is a club_events row of kind 'post', so it keeps the id in event_id. Adds only: one kind more.
--   1. chat_messages' kind check takes 'post'.
--   2. send_chat_message: an id in p_event that is a post its sender sees goes as a post; a Friends-only one only one
--      to one, to its poster or their friend. Not into a Going chat, as an Event.
--   3. get_chat_messages: a post's row in the card column, and a quoted post's words.
--   4. alert_chat_message from 20261207211804_launch_alerts.sql: "sent a post".

-- 1.
alter table public.chat_messages drop constraint chat_messages_kind_check;
alter table public.chat_messages add constraint chat_messages_kind_check check (kind in ('text', 'photo', 'event', 'post'));

-- 2. send_chat_message from 20261123025729_group_event_rule.sql, line for line but for posts.
create or replace function public.send_chat_message(p_chat uuid, p_to uuid, p_client uuid, p_body text default null,
                                         p_photo text default null, p_w int default null, p_h int default null,
                                         p_event uuid default null, p_reply uuid default null)
returns table (chat_id uuid, id uuid, created_at timestamptz)
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
  v_body text := nullif(btrim(coalesce(p_body, '')), '');
  v_kind text;
  v_chat uuid := p_chat;
  v_chat_kind text;
  v_other uuid;
  v_key text;
  v_them private.chat_members;
  v_request boolean := false;
  v_held boolean := false;
  v_young boolean := false;
  v_reply uuid;
  v_poster uuid;
  v_friends_only boolean;
begin
  v_kind := case when v_body is not null and p_photo is null and p_event is null then 'text'
                 when v_body is null and p_photo is not null and p_event is null then 'photo'
                 when v_body is null and p_photo is null and p_event is not null then 'event' end;
  if v_kind is null or p_client is null or char_length(v_body) > 2000 then
    raise exception 'chat_bad_message' using errcode = '22023';
  end if;
  if v_kind = 'photo' and (p_photo !~ ('^' || me::text || '/[0-9a-f-]{36}\.jpg$') or p_w is null or p_h is null) then
    raise exception 'chat_bad_message' using errcode = '22023';
  end if;
  -- An id in p_event may be a neighbour's post (BP app backlog 73): it goes as a post, if its sender sees it now.
  if v_kind = 'event' then
    select e.submitted_by, e.friends_only into v_poster, v_friends_only from public.club_events e
    where e.id = p_event and e.status = 'approved' and e.kind = 'post'
      and (not e.friends_only or private.sees_post(e.submitted_by)) and private.shows_poster(e.submitted_by);
    if found then
      v_kind := 'post';
    elsif not exists (select 1 from public.club_events e
                      where e.id = p_event and e.status = 'approved' and e.kind = 'event'
                        and private.sees_group_event(e.id)) then
      raise exception 'chat_event_gone' using errcode = '22023';
    end if;
  end if;

  return query select m.chat_id, m.id, m.created_at from public.chat_messages m
               where m.sender_id = me and m.client_id = p_client;
  if found then return; end if;

  if v_chat is null then
    if p_to is null or p_to = me or not private.findable(p_to) then
      raise exception 'chat_not_available' using errcode = '42501';
    end if;
    perform private.lock_pair(me, p_to);
    v_key := least(me, p_to)::text || ':' || greatest(me, p_to)::text;
    insert into private.chats (kind, direct_key) values ('direct', v_key) on conflict (direct_key) do nothing;
    select c.id into v_chat from private.chats c where c.direct_key = v_key;
    -- Writing to someone again takes back your own Delete.
    insert into private.chat_members (chat_id, user_id, accepted_at) values (v_chat, me, now())
      on conflict on constraint chat_members_pkey do update
      set accepted_at = coalesce(private.chat_members.accepted_at, excluded.accepted_at), declined_at = null;
    insert into private.chat_members (chat_id, user_id) values (v_chat, p_to)
      on conflict on constraint chat_members_pkey do nothing;
    v_other := p_to;
    v_chat_kind := 'direct';
  else
    select c.kind into v_chat_kind from private.chats c where c.id = v_chat;
    if not private.in_chat(v_chat) then
      raise exception '%', case when v_chat_kind in ('going', 'club') then 'chat_not_going' else 'chat_not_member' end
        using errcode = '42501';
    end if;
    if v_chat_kind = 'direct' then
      select m.user_id into v_other from private.chat_members m where m.chat_id = v_chat and m.user_id <> me;
      if v_other is null or not private.findable(v_other) then
        raise exception 'chat_not_available' using errcode = '42501';
      end if;
      perform private.lock_pair(me, v_other);
    end if;
  end if;

  -- A Friends-only post goes only one to one, to its poster or one of their friends: no one else could open it.
  if v_kind = 'post' and v_friends_only
     and (v_chat_kind <> 'direct' or (v_other is distinct from v_poster and private.relation(v_other, v_poster) is distinct from 'friends')) then
    raise exception 'chat_post_private' using errcode = '42501';
  end if;

  if v_chat_kind in ('going', 'club') then
    if v_kind = 'photo' or (v_kind in ('event', 'post') and v_chat_kind = 'going') then
      raise exception 'chat_text_only' using errcode = '42501';
    end if;
    if (select count(*) from public.chat_messages m
        where m.chat_id = v_chat and m.sender_id = me and m.created_at > now() - interval '10 minutes') >= 30 then
      raise exception 'chat_slow_down' using errcode = '42501';
    end if;
  end if;

  if v_chat_kind = 'direct' then
    select m.* into v_them from private.chat_members m where m.chat_id = v_chat and m.user_id = v_other;
    v_young := private.chat_minor(v_other) or private.chat_minor(me);
    if private.relation(me, v_other) = 'friends' then
      update private.chat_members m set accepted_at = coalesce(m.accepted_at, now()), declined_at = null
      where m.chat_id = v_chat and m.user_id = v_other;
    elsif v_them.accepted_at is null or v_young then
      if v_kind <> 'text' then
        raise exception 'chat_text_only' using errcode = '42501';
      end if;
      if exists (select 1 from public.chat_messages m where m.chat_id = v_chat and m.sender_id = me) then
        raise exception 'chat_waiting' using errcode = '42501';
      end if;
      if (select count(*) from public.chat_messages m
          where m.sender_id = me and m.request and m.created_at > now() - interval '24 hours') >= 20 then
        raise exception 'chat_limit' using errcode = '42501';
      end if;
      v_request := true;
      -- Kept with its sender: a chat with nothing its reader can see isn't on their list.
      v_held := v_them.declined_at is not null or v_young;
    end if;
  end if;

  -- The message it answers: only one in this chat that you can see. Gone or hidden meanwhile, the words still go.
  select m.id into v_reply from public.chat_messages m
  where m.id = p_reply and m.chat_id = v_chat and private.sees_message(m.chat_id, m.sender_id, m.held, m.hidden_at);

  return query
    insert into public.chat_messages as m (chat_id, sender_id, client_id, kind, body, photo_path, photo_w, photo_h,
                                           event_id, request, held, reply_to)
    values (v_chat, me, p_client, v_kind, v_body, p_photo, p_w, p_h, p_event, v_request, v_held, v_reply)
    returning m.chat_id, m.id, m.created_at;

  update private.chat_members m set last_read_at = now(), accepted_at = coalesce(m.accepted_at, now())
  where m.chat_id = v_chat and m.user_id = me;
end;
$$;

-- 3. get_chat_messages from 20261123025729_group_event_rule.sql, line for line but for posts: a post comes in
--    the card column as the Town feed sends it, and only while its reader may see it (else null: "isn't available").
create or replace function public.get_chat_messages(p_chat uuid, p_before timestamptz default null, p_limit int default 40)
returns table (id uuid, client_id uuid, sender_id uuid, kind text, body text, photo_path text, photo_w int, photo_h int,
               card jsonb, created_at timestamptz, sender jsonb, host boolean, reply jsonb, reactions jsonb)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
  v_adult boolean := coalesce((select p.birthday <= (now() at time zone 'America/Chicago')::date - interval '18 years'
                               from public.town_profiles p where p.user_id = me and p.birthday is not null), true);
  v_named boolean := exists (select 1 from private.chats c where c.id = p_chat and c.kind in ('going', 'club'));
  v_host uuid := (select e.submitted_by from private.chats c join public.club_events e on e.id = c.event_id
                  where c.id = p_chat);
begin
  return query
    with page as materialized (
      select m.* from public.chat_messages m
      where m.chat_id = p_chat and private.sees_message(m.chat_id, m.sender_id, m.held, m.hidden_at)
        and (p_before is null or m.created_at < p_before)
      order by m.created_at desc
      limit least(greatest(coalesce(p_limit, 40), 1), 100)
    ), cards as (
      select c.id, c.card
      from private.event_cards(array(select e.event_id from page e where e.event_id is not null)) c
      join public.club_events e on e.id = c.id
      where e.status = 'approved' and e.kind = 'event' and private.sees_group_event(e.id)
        and (v_adult or not private.adults_only(e.place_entry_id, e.club_id, e.title || ' ' || coalesce(e.description, '')))
    ), posts as (
      select e.id,
             jsonb_build_object('id', e.id, 'title', e.title, 'location', e.location, 'image_url', e.image_url,
                                'created_at', e.created_at, 'leaves_at', e.created_at + interval '7 days',
                                'heart_count', private.heart_count(e.id),
                                'hearted', exists (select 1 from public.event_likes h where h.event_id = e.id and h.user_id = me),
                                'kind', 'post',
                                'poster', pp.poster || jsonb_strip_nulls(jsonb_build_object(
                                  'aspect', e.image_aspect, 'more_photos', e.more_photos, 'friends_only', e.friends_only,
                                  'at_names', private.post_at_names(e.at_names), 'comments', private.comment_count(e.id))))
               as card
      from public.club_events e
      cross join lateral (select private.post_poster(e.submitted_by, e.tagged, e.as_place, e.as_page) as poster) pp
      where e.id in (select p.event_id from page p where p.kind = 'post')
        and e.kind = 'post' and e.status = 'approved'
        and (not e.friends_only or private.sees_post(e.submitted_by)) and private.shows_poster(e.submitted_by)
        and pp.poster is not null
    ), senders as materialized (
      select s.sender_id, to_jsonb(r) as who
      from (select distinct p.sender_id from page p where v_named) s
      cross join lateral private.neighbor_row(me, s.sender_id) r
      where s.sender_id = me or private.findable(s.sender_id)
    )
    select m.id, m.client_id, m.sender_id, m.kind, m.body, m.photo_path, m.photo_w, m.photo_h, coalesce(c.card, po.card), m.created_at,
           s.who, coalesce(m.sender_id = v_host, false),
           case when m.reply_to is null then null
                when q.id is null then jsonb_build_object('gone', true)
                else jsonb_build_object('gone', false, 'sender_id', q.sender_id, 'kind', q.kind, 'name', qp.display_name,
                                        'body', case q.kind when 'text' then left(q.body, 200)
                                                            when 'event' then qe.title
                                                            when 'post' then left(qo.title, 200) end) end,
           coalesce((select jsonb_agg(jsonb_build_object('user_id', r.user_id, 'emoji', r.emoji) order by r.updated_at, r.user_id)
                     from public.chat_reactions r
                     where r.message_id = m.id and r.emoji is not null
                       and (r.user_id = me or not private.blocked_between(me, r.user_id))), '[]'::jsonb)
    from page m
    left join public.chat_messages q
      on q.id = m.reply_to and private.sees_message(q.chat_id, q.sender_id, q.held, q.hidden_at)
    -- Its writer's name only where the chat would show it.
    left join public.town_profiles qp on qp.user_id = q.sender_id and (q.sender_id = me or private.findable(q.sender_id))
    -- A quoted Event's title, under the same rules as its card: a Group's only to who sees it, and one kept to adults
    -- not to someone under 18.
    left join public.club_events qe
      on qe.id = q.event_id and qe.status = 'approved' and qe.kind = 'event' and private.sees_group_event(qe.id)
     and (v_adult or not private.adults_only(qe.place_entry_id, qe.club_id, qe.title || ' ' || coalesce(qe.description, '')))
    -- A quoted post's words, under the same rules as its card.
    left join public.club_events qo
      on q.kind = 'post' and qo.id = q.event_id and qo.kind = 'post' and qo.status = 'approved'
     and (not qo.friends_only or private.sees_post(qo.submitted_by)) and private.shows_poster(qo.submitted_by)
    left join cards c on m.kind = 'event' and c.id = m.event_id
    left join posts po on m.kind = 'post' and po.id = m.event_id
    left join senders s on s.sender_id = m.sender_id
    order by m.created_at desc;
end;
$$;

-- 4.
create or replace function private.alert_chat_message()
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
  v_said := case new.kind when 'text' then ': ' || new.body when 'photo' then ' sent a photo' when 'post' then ' sent a post' else ' sent an Event' end;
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
    v_said := case new.kind when 'text' then new.body when 'photo' then 'Sent a photo' when 'post' then 'Sent a post' else 'Sent an Event' end;
  end if;
  perform private.push(private.chat_audience(new.chat_id, new.sender_id), v_kind, v_title, v_said,
                       p_chat := new.chat_id, p_thread := new.chat_id::text);
  return null;
exception when others then
  raise warning 'alert_chat_message: %', sqlerrm;
  return null;
end;
$$;
