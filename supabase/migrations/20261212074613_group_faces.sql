-- The faces on a Group page's cards (BP app docs/plans/start-a-group, ticket 10; Figma frame 4). Jesse's yes is still
-- needed before this is applied: it was not on the run's list (only group_look was).
--   1. private.group_adds: who put a get-together on their Calendar. Until now that stayed on each phone
--      (GroupAgenda); the Next card shows the members who added it. Leaving the Group takes a member's adds with it.
--   2. set_group_add: a member's Add, or taking it back.
--   3. get_group_faces: for those inside the Group only (members, its Admin), never the caller themself:
--      `members`, up to 6, friends first, then longest in; `chat`, the last 3 who wrote among the Group chat's last 50
--      messages; `next`, up to 4 who added the get-together on p_day at p_time, friends first, and `next_count`, all of
--      them; `friends_in`, the ids of the caller's friends in the Group, whom Invite friends leaves out. Nobody hidden
--      from the caller (blocked either way, or not findable) is shown or counted.

-- 1.
create table private.group_adds (
  club_id uuid not null,
  user_id uuid not null,
  day date not null,
  -- "18:00", or '' when the Group gives no time.
  time text not null default '',
  at timestamptz not null default now(),
  primary key (club_id, user_id, day, time),
  foreign key (club_id, user_id) references public.club_members (club_id, user_id) on delete cascade
);
create index group_adds_day on private.group_adds (club_id, day, time);
revoke all on private.group_adds from public, anon, authenticated;

-- 2.
create function public.set_group_add(p_club uuid, p_day date, p_time text, p_on boolean)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
  v_time text := coalesce(p_time, '');
begin
  if not exists (select 1 from public.club_members m where m.club_id = p_club and m.user_id = me) then
    raise exception 'only a member adds' using errcode = '42501';
  end if;
  if p_day is null or char_length(v_time) > 5 then
    raise exception 'a day, and a time like 18:00' using errcode = '22023';
  end if;
  if p_on then
    insert into private.group_adds (club_id, user_id, day, time) values (p_club, me, p_day, v_time)
    on conflict do nothing;
  else
    delete from private.group_adds where club_id = p_club and user_id = me and day = p_day and time = v_time;
  end if;
end;
$$;
revoke execute on function public.set_group_add(uuid, date, text, boolean) from public, anon;
grant execute on function public.set_group_add(uuid, date, text, boolean) to authenticated;

-- 3. Each face is {"user_id", "display_name", "avatar_url"}.
create function public.get_group_faces(p_club uuid, p_day date default null, p_time text default null)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
  v_next jsonb;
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
                              and private.relation(me, m.user_id) = 'friends'), '[]'::jsonb));
end;
$$;
revoke execute on function public.get_group_faces(uuid, date, text) from public, anon;
grant execute on function public.get_group_faces(uuid, date, text) to authenticated;
