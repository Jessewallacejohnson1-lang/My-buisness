-- The 1.0.1 alerts (BP app docs/plans/notifications, ticket 04; Jesse's "i agree" at Check-in 1, 2026-12-08). Six
-- more kinds, each a switch in Settings > Notifications, through the one sender private.push
-- (20261207211804_launch_alerts.sql):
--   event_today     the morning of an Event you're Going to: 9 AM, or 7 AM for one that starts before 9 (Q1)
--   game_final      the final of a game you're Going to, once, only while the game is a day old at most
--   group_invite    a member invited you to their Group
--   group_event     a Group you're in added an Event (Q3: its Events only, never a change of its meeting days)
--   group_yes       a private Group said yes to your ask
--   friend_going    a Friend is Going to an Event you hearted; off until the person turns it on (push_on)
-- A Claim's alert is business-accounts 04's (tell_claims), with no switch (Q2).
--
--   1. The switches: push_off's check takes the new kinds; push_on keeps the kinds that start off (friend_going).
--      get_push_off and set_push_off answer and take one list of kinds off, as the app reads it.
--   2. private.push_sent and private.once: each person hears each Event's morning, final and friend-going once, how
--      ever the Going or the score comes and goes.
--   3. push_people from 20261207211804_launch_alerts.sql, line for line but for the badge, now only on a message or
--      friend kind (null on any other, which send-push leaves off, so the phone keeps its number: counting it for
--      everyone Going was the slow part), and friend_going only for those who turned it on.
--   4-8. One function and trigger per kind; private.morning_alerts runs from cron.
--
-- Roll back: select cron.unschedule('morning-alerts'); drop trigger club_events_final_alert,
-- club_events_group_alert on public.club_events, club_invites_alert on private.club_invites, club_members_yes_alert on
-- public.club_members, event_rsvps_friend_alert on public.event_rsvps; drop the functions and private.push_sent
-- made here; put back get_push_off, set_push_off and push_people from 20261207211804_launch_alerts.sql; alter table
-- public.town_profiles drop column push_on, and put back push_off's check from that file.

-- 1.
alter table public.town_profiles drop constraint town_profiles_push_off_kinds;
alter table public.town_profiles
  add constraint town_profiles_push_off_kinds check (push_off <@ array['message', 'going_chat', 'group_chat',
    'friend_request', 'friend_accepted', 'event_changed', 'comment', 'post_review', 'event_today', 'game_final',
    'group_invite', 'group_event', 'group_yes']),
  add column push_on text[] not null default '{}'
    constraint town_profiles_push_on_kinds check (push_on <@ array['friend_going']);

-- The kinds the caller has off: those turned off, and those that start off and weren't turned on.
create or replace function public.get_push_off()
returns text[]
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(t.push_off, '{}')
         || array(select k from unnest(array['friend_going']) k where not coalesce(k = any(t.push_on), false))
  from (select 1) one
  left join public.town_profiles t on t.user_id = auth.uid()
$$;

-- Turns one kind off or back on, on the caller's own row (made if it isn't there yet), and answers the kinds now off.
-- A kind that starts off is kept in push_on while it's on. A kind in neither list is refused by the column checks.
create or replace function public.set_push_off(p_kind text, p_off boolean)
returns text[]
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then
    return null;
  end if;
  if p_kind = 'friend_going' then
    insert into public.town_profiles as t (user_id, push_on)
    values (auth.uid(), case when p_off then '{}' else array[p_kind] end)
    on conflict (user_id) do update
      set push_on = case when p_off then array_remove(t.push_on, p_kind)
                         else array(select distinct k from unnest(t.push_on || p_kind) k order by k) end;
  else
    insert into public.town_profiles as t (user_id, push_off)
    values (auth.uid(), case when p_off then array[p_kind] else '{}' end)
    on conflict (user_id) do update
      set push_off = case when p_off then array(select distinct k from unnest(t.push_off || p_kind) k order by k)
                          else array_remove(t.push_off, p_kind) end;
  end if;
  return public.get_push_off();
end;
$$;

-- 2.
create table private.push_sent (
  user_id uuid not null references auth.users (id) on delete cascade,
  kind text not null,
  key uuid not null,
  sent_at timestamptz not null default now(),
  primary key (user_id, kind, key)
);
revoke all on private.push_sent from public, anon, authenticated;

-- Of p_users, those not yet told this kind about this key, now marked told.
create function private.once(p_users uuid[], p_kind text, p_key uuid)
returns uuid[]
language sql
volatile
security definer
set search_path = ''
as $$
  with told as (
    insert into private.push_sent (user_id, kind, key)
    select distinct u, p_kind, p_key from unnest(p_users) u where u is not null
    on conflict do nothing
    returning user_id
  )
  select coalesce(array_agg(user_id), '{}') from told
$$;

-- 3.
create or replace function public.push_people(p_users uuid[], p_kind text)
returns table (user_id uuid, badge int)
language sql
stable
security definer
set search_path = ''
as $$
  select x.u, case when p_kind not in ('message', 'going_chat', 'group_chat', 'friend_request', 'friend_accepted')
                   then null
                   when exists (select 1 from public.push_tokens k where k.user_id = x.u)
                   then private.badge_of(x.u) else 0 end
  from (select distinct u from unnest(p_users) u where u is not null) x
  left join public.town_profiles t on t.user_id = x.u
  where p_kind = 'test' or (not coalesce(p_kind = any(t.push_off), false)
                            and (p_kind <> 'friend_going' or coalesce(p_kind = any(t.push_on), false)))
$$;

-- "4 PM", "7:30 AM"; null when the start doesn't read ("TBA", all day).
create function private.time_words(p_start text)
returns text
language sql
immutable
set search_path = ''
as $$
  select replace(to_char(make_time(m / 60, m % 60, 0), 'FMHH12:MI AM'), ':00 ', ' ')
  from (select private.start_minutes(p_start) as m) t
  where m is not null
$$;

-- 4. The morning of: at 7 AM the Events that start before 9, at 9 AM the rest of the day's. Cron calls it at four UTC
-- hours, so 7 and 9 in Central time land in them in winter and summer; any other hour sends nothing. p_now lets a
-- proof send one now. An Event of several days alerts on its first. Its words: "Rocktoberfest is today at 4 PM."
create function private.morning_alerts(p_now timestamptz default now())
returns int
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_local timestamp := p_now at time zone 'America/Chicago';
  v_hour int := extract(hour from v_local);
  r record;
  v_sent int := 0;
  v_users uuid[];
begin
  if v_hour not in (7, 9) then
    return 0;
  end if;
  for r in
    select e.id, e.title, private.time_words(e.start_time) as at
    from public.club_events e
    where e.kind = 'event' and e.status = 'approved' and e.cancelled_at is null
      and e.event_date = v_local::date
      and (v_hour = 9 or private.start_minutes(e.start_time) < 9 * 60)
      and exists (select 1 from public.event_rsvps x where x.event_id = e.id)
  loop
    v_users := private.once(array(select x.user_id from public.event_rsvps x where x.event_id = r.id),
                            'event_today', r.id);
    perform private.push(v_users, 'event_today', null,
                         r.title || ' is today' || coalesce(' at ' || r.at, '') || '.',
                         'https://blockpartymn.com/e/' || r.id, p_collapse := 'today-' || r.id);
    v_sent := v_sent + cardinality(v_users);
  end loop;
  return v_sent;
end;
$$;

-- 5. A game's final, to the people Going, once (the score may be cleared and read again). A score set on a game more
-- than a day old (an audit's hand fix) tells nobody. "Johnnies beat Gusties 33–23", the winner's score first, each team
-- by its nickname as the game card names it; "Bennies beat Macalester 5–4 on penalties"; "Johnnies tied Gusties 7–7".
create function private.alert_game_final()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_names text[];
  v_kicks int[];
  v_win int;
  v_score int[];
  v_words text;
begin
  if new.status <> 'approved' or new.cancelled_at is not null or new.sport is null
     or cardinality(new.team_ids) <> 2
     or new.event_date < (now() at time zone 'America/Chicago')::date - 1 then
    return null;
  end if;
  v_names := array(select coalesce(t.nickname, t.short_name, t.name, k.id)
                   from unnest(new.team_ids) with ordinality as k(id, n)
                   left join public.teams t on t.id = k.id order by k.n);
  if new.final_score[1] = new.final_score[2] then
    v_kicks := array(select jsonb_array_elements_text(new.live_score -> 'shootout' -> 'score')::int);
    if cardinality(v_kicks) = 2 and v_kicks[1] <> v_kicks[2] then
      v_win := case when v_kicks[1] > v_kicks[2] then 1 else 2 end;
      v_score := v_kicks;
    end if;
  else
    v_win := case when new.final_score[1] > new.final_score[2] then 1 else 2 end;
    v_score := new.final_score;
  end if;
  v_words := case when v_win is null
    then v_names[1] || ' tied ' || v_names[2] || ' ' || new.final_score[1] || '–' || new.final_score[2] || '.'
    else v_names[v_win] || ' beat ' || v_names[3 - v_win] || ' ' || v_score[v_win] || '–' || v_score[3 - v_win]
         || case when new.final_score[1] = new.final_score[2] then ' on penalties' else '' end || '.' end;
  perform private.push(private.once(array(select r.user_id from public.event_rsvps r where r.event_id = new.id),
                                    'game_final', new.id),
                       'game_final', null, v_words, 'https://blockpartymn.com/e/' || new.id,
                       p_collapse := 'final-' || new.id);
  return null;
exception when others then
  raise warning 'alert_game_final: %', sqlerrm;
  return null;
end;
$$;
create trigger club_events_final_alert after update of final_score on public.club_events
  for each row when (old.final_score is null and new.final_score is not null)
  execute function private.alert_game_final();

-- 6. A Group's new Event, once it is live (the check approves it, or it is written approved), to the Group's members
-- but its poster and anyone either side blocked. "St. Cloud River Runners added an event: Long Run, Sat, Dec 12 · 7 AM."
create function private.alert_group_event()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- An update alerts only for an Event going live: a trigger's WHEN can't read old on an insert.
  if (tg_op = 'UPDATE' and old.status = 'approved') or new.cancelled_at is not null
     or new.event_date < (now() at time zone 'America/Chicago')::date then
    return null;
  end if;
  perform private.push(array(select m.user_id from public.club_members m
                             where m.club_id = new.club_id and m.user_id is distinct from new.submitted_by
                               and not private.blocked_between(m.user_id, new.submitted_by)),
                       'group_event', null,
                       (select g.name from public.clubs g where g.id = new.club_id) || ' added an event: '
                         || new.title || ', ' || private.when_words(new.event_date, new.start_time) || '.',
                       'https://blockpartymn.com/e/' || new.id);
  return null;
exception when others then
  raise warning 'alert_group_event: %', sqlerrm;
  return null;
end;
$$;
create trigger club_events_group_alert after insert or update of status on public.club_events
  for each row when (new.club_id is not null and new.kind = 'event' and new.status = 'approved'
                     and new.submitted_by is not null)
  execute function private.alert_group_event();

-- 7. A Group invite, and a private Group's yes to your ask. An invite is one row per Group and person, so it alerts once.
create function private.alert_group_invite()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if private.blocked_between(new.user_id, new.invited_by) then
    return null;
  end if;
  perform private.push(array[new.user_id], 'group_invite', null,
                       (select btrim(p.display_name) from public.town_profiles p where p.user_id = new.invited_by)
                         || ' invited you to ' || (select g.name from public.clubs g where g.id = new.club_id) || '.',
                       'https://blockpartymn.com/g/' || new.club_id);
  return null;
exception when others then
  raise warning 'alert_group_invite: %', sqlerrm;
  return null;
end;
$$;
create trigger club_invites_alert after insert on private.club_invites
  for each row execute function private.alert_group_invite();

create function private.alert_group_yes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- answer_join's yes deletes the ask and puts the person in: an Admin adding someone to a private Group. Anyone
  -- joining on their own (an invite, a public Group) is the one writing the row.
  if new.user_id = auth.uid() or not exists (select 1 from public.clubs g where g.id = new.club_id and g.private) then
    return null;
  end if;
  perform private.push(array[new.user_id], 'group_yes', null,
                       (select g.name from public.clubs g where g.id = new.club_id) || ' accepted your request.',
                       'https://blockpartymn.com/g/' || new.club_id);
  return null;
exception when others then
  raise warning 'alert_group_yes: %', sqlerrm;
  return null;
end;
$$;
create trigger club_members_yes_alert after insert on public.club_members
  for each row execute function private.alert_group_yes();

-- 8. A Friend is Going to an Event you hearted, once per Event, and only as the friends' Going row would show it
-- (get_town_feed's `going`): the Goer shares plans with friends and can be found, and the Event hasn't ended.
-- "Junie Okonkwo is going to Music in Millstream Park."
create function private.alert_friend_going()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  e public.club_events;
  v_name text;
begin
  select x.* into e from public.club_events x where x.id = new.event_id;
  if e.status <> 'approved' or e.cancelled_at is not null
     or coalesce(e.end_at, (e.event_date + 1)::timestamp at time zone 'America/Chicago') <= now() then
    return null;
  end if;
  select btrim(p.display_name) into v_name
  from public.town_profiles p join auth.users u on u.id = p.user_id
  where p.user_id = new.user_id and p.plans_to_friends and p.display_name ~ '[[:alpha:]]'
    and not coalesce(u.is_anonymous, false);
  if v_name is null then
    return null;
  end if;
  perform private.push(private.once(array(
                         select l.user_id from public.event_likes l
                         join private.friendships f on f.a = least(l.user_id, new.user_id)
                                                   and f.b = greatest(l.user_id, new.user_id)
                         join public.town_profiles t on t.user_id = l.user_id
                         where l.event_id = new.event_id and l.user_id <> new.user_id
                           and 'friend_going' = any(t.push_on)
                           and not private.blocked_between(l.user_id, new.user_id)),
                         'friend_going', new.event_id),
                       'friend_going', null, v_name || ' is going to ' || e.title || '.',
                       'https://blockpartymn.com/e/' || new.event_id);
  return null;
exception when others then
  raise warning 'alert_friend_going: %', sqlerrm;
  return null;
end;
$$;
create trigger event_rsvps_friend_alert after insert on public.event_rsvps
  for each row execute function private.alert_friend_going();

select cron.schedule('morning-alerts', '0 12-15 * * *', $$select private.morning_alerts()$$);

-- Who runs what: the app its two, nobody the rest.
revoke all on function public.get_push_off(), public.set_push_off(text, boolean) from public, anon;
grant execute on function public.get_push_off(), public.set_push_off(text, boolean) to authenticated;
revoke all on function public.push_people(uuid[], text) from public, anon, authenticated;
grant execute on function public.push_people(uuid[], text) to service_role;
revoke all on function private.once(uuid[], text, uuid), private.time_words(text), private.morning_alerts(timestamptz)
  from public, anon, authenticated;
