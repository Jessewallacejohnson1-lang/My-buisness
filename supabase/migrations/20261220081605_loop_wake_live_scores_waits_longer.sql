-- App health loop 406 (2026-12-19): the every-minute wake of live-scores failed 6 runs of 1,800 with "Operation timed
-- out after 3002 milliseconds". The function answers once it has asked the database for the live games, which took
-- up to 2.7 s in its logs, and on those runs just over 3 s; it went on listening each time, so only the wake's run
-- failed. The wake now waits 10 seconds, well inside its minute. Copied from 20261031013635_live_scores_fail_out_loud.
create or replace function private.wake_live_scores()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_status int;
  v_body text;
begin
  if not exists (select 1 from private.live_games(now())) then return; end if;
  -- The function answers once it has the live games and listens in the background: up to about 3 s, so 10 at most.
  perform extensions.http_set_curlopt('CURLOPT_TIMEOUT', '10');
  select r.status, r.content into v_status, v_body
  from extensions.http(('POST', 'https://lxdgwhvqjqmqliobwjpi.supabase.co/functions/v1/live-scores',
    array[extensions.http_header('User-Agent', 'BlockPartyBot/1.0 (+https://blockpartystjoe.com)')],
    'application/json', '{}')::extensions.http_request) r;
  if v_status not between 200 and 299 then
    raise exception 'live-scores answered %: %', v_status, left(v_body, 200);
  end if;
end;
$$;
