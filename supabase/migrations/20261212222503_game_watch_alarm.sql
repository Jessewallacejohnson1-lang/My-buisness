-- Jesse's phone buzzes only when a game will still fail (BP app docs/plans/learning-loops/issues/28-game-watch-phone.md,
-- spec 24 Solution 4). The Mac's day run writes private.game_day_runs (20261212220124_game_day_runs.sql): a two_hours
-- row with left_why ([{check, why, miss}]) says what the run could not fix and why; capped, that the day's 3 tries were
-- used before it. A day_before row never buzzes: the night still has its chance. The database also sends "the Mac was
-- asleep" when a game is 1 hour 45 minutes from its start with no two_hours row (a started one is the Mac awake), so a
-- sleeping Mac still warns. A fix that worked sends nothing (it shows in the morning report's Learned block).
--
-- One push per game and slot, never a second; one cap push a day at most, for all the games capped then. The push goes
-- through the same ntfy topic as private.live_dark_alarm (Vault secret 'live_alarm'), which stays as it is. Every
-- minute, as live-dark.

create table private.game_alerts (
  event_id uuid not null references public.club_events (id) on delete cascade,
  slot     text not null check (slot in ('day_before', 'two_hours')),
  sent_at  timestamptz,  -- null: the send failed (why says how) and the next minute tries again
  why      text,
  capped   boolean not null default false,  -- sent as the day's cap push
  primary key (event_id, slot)
);
alter table private.game_alerts enable row level security;
revoke all on private.game_alerts from anon, authenticated;

-- The pushes due now: (games, their slots, the words). The words: the game's title and time first, then why, under 120
-- characters. Games are the Game watch's own (game_watch.py load and kept): the next 7 days', not taken out, not
-- cancelled, no final, and no copy not shown beside its shown game.
create or replace function private.game_watch_pushes(p_now timestamptz default now())
returns table (ids uuid[], slots text[], message text, capped boolean)
language sql
stable
set search_path = ''
as $$
  with games as (
    select e.id, e.event_date, e.start_time, e.status, e.team_ids, private.live_start(e.event_date, e.start_time) as starts_at,
           left(e.title, 50) || ', ' || to_char(e.event_date, 'Dy') || ' '
             || coalesce(nullif(btrim(e.start_time), ''), 'no time') as head
    from public.club_events e
    where e.team_ids is not null and e.cancelled_at is null and e.final_score is null and e.status <> 'rejected'
      and e.event_date between (p_now at time zone 'America/Chicago')::date
                           and (p_now at time zone 'America/Chicago')::date + 7
  ),
  ahead as (
    select g.* from games g
    where coalesce(g.starts_at > p_now, g.event_date >= (p_now at time zone 'America/Chicago')::date)
  ),
  failed as (
    select g.id, r.slot, r.capped, g.head, g.starts_at, r.left_why
    from private.game_day_runs r join ahead g on g.id = r.event_id
    where r.slot = 'two_hours' and (r.left_why is not null or r.capped)
  ),
  -- The day job works 6 AM to 8 PM: a game whose check could only fall outside that (before 6:30 AM, or from 8 PM) is
  -- not a sleeping Mac.
  asleep as (
    select g.id, 'two_hours'::text as slot, g.head, g.starts_at
    from ahead g
    cross join lateral (select greatest(g.starts_at - interval '1 hour 45 minutes',
                                        (g.event_date + time '06:30') at time zone 'America/Chicago') as due) d
    where g.starts_at is not null and p_now >= d.due and d.due < (g.event_date + time '20:00') at time zone 'America/Chicago'
      and not exists (select 1 from private.game_day_runs r where r.event_id = g.id and r.slot = 'two_hours')
      and (g.status = 'approved'
           or not exists (select 1 from games o where o.status = 'approved' and o.event_date = g.event_date
                            and o.start_time is not distinct from g.start_time
                            and o.team_ids @> g.team_ids and g.team_ids @> o.team_ids))
  ),
  unsent as (
    select f.* from failed f
    where not exists (select 1 from private.game_alerts a where a.event_id = f.id and a.slot = f.slot and a.sent_at is not null)
  ),
  capped as (
    select array_agg(u.id order by u.starts_at, u.id) as ids, array_agg(u.slot order by u.starts_at, u.id) as slots
    from unsent u where u.capped
      and not exists (select 1 from private.game_alerts a where a.capped and a.sent_at is not null
                        and (a.sent_at at time zone 'America/Chicago')::date = (p_now at time zone 'America/Chicago')::date)
  )
  select array[u.id], array[u.slot],
         left(u.head || ': ' || coalesce(u.left_why -> 0 ->> 'miss', 'a problem') || ', '
              || case when u.left_why -> 0 ->> 'why' like 'no unattended sign-in%' then 'the Mac has no Claude sign-in'
                      else coalesce(u.left_why -> 0 ->> 'why', 'not fixed') end || '.'
              || case n when 1 then '' when 2 then ' 1 more problem.' else format(' %s more problems.', n - 1) end, 119),
         false
  from unsent u
  cross join lateral (select jsonb_array_length(u.left_why) as n) p
  where not u.capped
  union all
  select c.ids, c.slots,
         left((select u.head from unsent u where u.id = c.ids[1] and u.slot = c.slots[1])
              || ': today''s 3 fixes are used.'
              || case cardinality(c.ids) when 1 then '' when 2 then ' 1 more game waits too.'
                   else format(' %s more games wait too.', cardinality(c.ids) - 1) end, 119),
         true
  from capped c where c.ids is not null
  union all
  select array[s.id], array[s.slot], left(s.head || ': the Mac was asleep, so no check 2 hours before.', 119), false
  from asleep s
  where not exists (select 1 from private.game_alerts a where a.event_id = s.id and a.slot = s.slot and a.sent_at is not null)
$$;

create or replace function private.game_watch_alarm(p_now timestamptz default now())
returns void
language plpgsql
set search_path = ''
as $$
declare
  d record;
  v_topic text;
  v_status int;
  v_body text;
  v_why text;
begin
  for d in select * from private.game_watch_pushes(p_now) loop
    v_why := null;
    begin
      select s.decrypted_secret into v_topic from vault.decrypted_secrets s where s.name = 'live_alarm';
      if v_topic is null then raise exception 'no live_alarm secret in Vault'; end if;
      perform extensions.http_set_curlopt('CURLOPT_TIMEOUT', '10');
      select r.status, r.content into v_status, v_body
      from extensions.http(('POST', 'https://ntfy.sh/',
        array[extensions.http_header('User-Agent', 'BlockPartyBot/1.0 (+https://blockpartystjoe.com)')], 'application/json',
        jsonb_build_object('topic', v_topic, 'title', 'Game watch', 'message', d.message, 'priority', 4,
                           'tags', jsonb_build_array('warning'))::text)::extensions.http_request) r;
      if v_status not between 200 and 299 then
        raise exception 'ntfy answered %: %', v_status, left(v_body, 200);
      end if;
    exception when others then
      v_why := left(sqlerrm, 200);
    end;
    insert into private.game_alerts as a (event_id, slot, sent_at, why, capped)
    select g.id, g.slot, case when v_why is null then p_now end, v_why, d.capped
    from unnest(d.ids, d.slots) as g (id, slot)
    on conflict (event_id, slot) do update set sent_at = excluded.sent_at, why = excluded.why, capped = excluded.capped;
  end loop;
end;
$$;

revoke execute on function private.game_watch_pushes(timestamptz) from public;
revoke execute on function private.game_watch_alarm(timestamptz) from public;

select cron.schedule('game-watch-alarm', '* * * * *', $$select private.game_watch_alarm()$$);
