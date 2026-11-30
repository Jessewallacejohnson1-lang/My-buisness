-- The morning job's risks from the data audit (BP app data-audit 07: OPS-02, OPS-05, OPS-08; Jesse: "All three").

-- 1. The weather call waits 30 seconds, as morning_check's does. The hourly alerts read takes longer than 3, so most runs
--    on the hour failed though the read itself finished, and the 8 AM email named timeouts that were not real (OPS-02).
--    Otherwise line for line 20261114135440_weather_tracker.sql's wake_weather.
create or replace function private.wake_weather()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_status int;
  v_body text;
begin
  perform extensions.http_set_curlopt('CURLOPT_TIMEOUT', '30');
  select r.status, r.content into v_status, v_body
  from extensions.http(('POST', 'https://lxdgwhvqjqmqliobwjpi.supabase.co/functions/v1/weather',
    array[extensions.http_header('User-Agent', 'BlockPartyBot/1.0 (+https://blockpartystjoe.com)')],
    'application/json', '{}')::extensions.http_request) r;
  if v_status not between 200 and 299 then
    raise exception 'weather answered %: %', v_status, left(v_body, 200);
  end if;
end;
$$;

-- 2. The 8 AM emails' own failures, for the next morning's report (OPS-05). Only morning_problems read cron's failures,
--    inside the job that failed, so a dead sender sent nothing and looked like a good morning. The Watch key may ask.
create function public.email_runs_failed(p_since timestamptz)
returns setof text
language sql
stable
security definer
set search_path = ''
as $$
  select j.jobname || ' failed at ' || to_char(d.start_time at time zone 'America/Chicago', 'FMMon FMDD FMHH12:MI AM')
         || ': ' || left(regexp_replace(coalesce(d.return_message, ''), '\s+', ' ', 'g'), 150)
  from cron.job_run_details d
  join cron.job j on j.jobid = d.jobid
  where j.jobname in ('morning-check', 'waitlist-email') and d.status = 'failed' and d.start_time > p_since
  order by d.start_time;
$$;

revoke execute on function public.email_runs_failed(timestamptz) from public, anon, authenticated;
grant execute on function public.email_runs_failed(timestamptz) to watch, service_role;

-- 3. pg_cron's run history is kept 30 days (OPS-08): live-scores and live-dark run every minute, about 3,000 rows a day,
--    and nothing cleared it (94,000 rows since Aug 6, the largest table). The 8 AM email reads only the last day.
select cron.schedule('cron-history-clean-up', '45 8 * * *',
  $$delete from cron.job_run_details where start_time < now() - interval '30 days'$$);
