-- BP app app health loop 300 and 302: the town-files job waits 90 s for its function, not 30.
--
-- On 2026-12-17 the job failed twice ("Operation timed out after 30002 milliseconds") while the function it had
-- woken finished 30.8 s and 43.4 s after the job started, with all 24 files kept: a run takes 11 s on a usual
-- day, and in those two minutes the platform held its reads (one plain read of teams waited 16 s). So a failed run
-- said nothing had been made when everything had. 90 s is twice the slowest run that finished, and under the
-- database's own 120 s statement limit and the function's 150 s, so a run that fails now is a function that
-- refused or hung.
--
-- private.wake_town_files: 20261211120102_town_files.sql's, the wait alone changed.
create or replace function private.wake_town_files()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_status int;
  v_body text;
begin
  perform extensions.http_set_curlopt('CURLOPT_TIMEOUT', '90');
  select r.status, r.content into v_status, v_body
  from extensions.http(('POST', 'https://lxdgwhvqjqmqliobwjpi.supabase.co/functions/v1/town-files',
    array[extensions.http_header('User-Agent', 'BlockPartyBot/1.0 (+https://blockpartystjoe.com)')],
    'application/json', '{}')::extensions.http_request) r;
  if v_status not between 200 and 299 then
    raise exception 'town-files answered %: %', v_status, left(v_body, 200);
  end if;
end;
$$;

revoke execute on function private.wake_town_files() from public;
