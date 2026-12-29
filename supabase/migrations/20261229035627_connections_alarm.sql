-- Jesse's phone hears before the live database runs out of connections (BP app
-- docs/plans/backlog/issues/149-database-connections-ran-out.md). On 2026-12-28 it was full on and off from 9:50 AM:
-- 118 scheduled jobs could not connect that day, and by 9:20 PM neighbours could not sign in. Nobody was told.
--
-- Every minute, private.connections_check() counts the connections, keeps the day's highest count with who held them,
-- and sends one push a day through the same ntfy topic as private.live_dark_alarm (Vault secret 'live_alarm') when:
-- - four fifths of the slots a neighbour can use are taken (70 of 87 on Small; it moves with the compute size), or
-- - a scheduled job could not connect in the last 10 minutes. This check is such a job, so a database that fills
--   within a minute keeps it out too: it then tells as soon as it gets in.

create table private.connection_days (
  day     date primary key,        -- in St. Joseph
  peak    int not null,            -- the most connections at one check
  usable  int not null,            -- the slots open to all but a superuser, at that check
  peak_at timestamptz not null,
  held    jsonb not null,          -- {role: connections} at the peak
  sent_at timestamptz,             -- the day's push; null: none, or the send failed (why) and the next minute tries again
  why     text
);
alter table private.connection_days enable row level security;
revoke all on private.connection_days from anon, authenticated;

-- One check: `p_held` is {role: connections}, `p_usable` the slots, `p_refused` the jobs turned away in the last 10 minutes.
create or replace function private.connections_alarm(p_held jsonb, p_usable int, p_refused int, p_now timestamptz default now())
returns void
language plpgsql
set search_path = ''
as $$
declare
  v_day date := (p_now at time zone 'America/Chicago')::date;
  v_n int := (select coalesce(sum(h.value::int), 0) from jsonb_each_text(p_held) h);
  v_topic text;
  v_status int;
  v_body text;
begin
  insert into private.connection_days as d (day, peak, usable, peak_at, held) values (v_day, v_n, p_usable, p_now, p_held)
  on conflict (day) do update set peak = excluded.peak, usable = excluded.usable, peak_at = excluded.peak_at, held = excluded.held
    where excluded.peak > d.peak;
  if (v_n < p_usable * 0.8 and p_refused = 0)
     or exists (select 1 from private.connection_days d where d.day = v_day and d.sent_at is not null) then
    return;
  end if;
  begin
    select s.decrypted_secret into v_topic from vault.decrypted_secrets s where s.name = 'live_alarm';
    if v_topic is null then raise exception 'no live_alarm secret in Vault'; end if;
    perform extensions.http_set_curlopt('CURLOPT_TIMEOUT', '10');
    select r.status, r.content into v_status, v_body
    from extensions.http(('POST', 'https://ntfy.sh/',
      array[extensions.http_header('User-Agent', 'BlockPartyBot/1.0 (+https://blockpartystjoe.com)')], 'application/json',
      jsonb_build_object('topic', v_topic,
        'title', case when p_refused > 0 then 'The database was full' else 'The database is almost full' end,
        'message', format('%s of %s connections in use%s. Neighbors may not be able to sign in. Tell Claude: backlog 149.',
                          v_n, p_usable, case when p_refused > 0 then format(', and %s jobs were turned away', p_refused) else '' end),
        'priority', 4, 'tags', jsonb_build_array('warning'))::text)::extensions.http_request) r;
    if v_status not between 200 and 299 then
      raise exception 'ntfy answered %: %', v_status, left(v_body, 200);
    end if;
    update private.connection_days d set sent_at = p_now, why = null where d.day = v_day;
  exception when others then
    update private.connection_days d set why = left(sqlerrm, 200) where d.day = v_day;
  end;
end;
$$;

create or replace function private.connections_check()
returns void
language sql
set search_path = ''
as $$
  select private.connections_alarm(
    (select coalesce(jsonb_object_agg(s.role, s.n), '{}')
     from (select coalesce(a.usename::text, '-') as role, count(*) as n from pg_catalog.pg_stat_activity a
           where a.backend_type = 'client backend' group by 1) s),
    current_setting('max_connections')::int - current_setting('superuser_reserved_connections')::int
      - current_setting('reserved_connections')::int,
    (select count(*)::int from cron.job_run_details d
     where d.status = 'failed' and d.return_message = 'connection failed' and d.start_time > now() - interval '10 minutes'))
$$;

revoke execute on function private.connections_alarm(jsonb, int, int, timestamptz) from public;
revoke execute on function private.connections_check() from public;

select cron.schedule('connections', '* * * * *', $$select private.connections_check()$$);
