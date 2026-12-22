-- Every picture writer retires through public.retire_pictures (BP app agent-architecture 26; the function is
-- 20261222045425_retire_pictures.sql). Apply after iOS main's sources/scripts call place_photos.retire: until then the
-- morning's photo step still calls retire_own_event_photos.
--
-- 1. public.judge_photos: its verdict as before; a 'down' now comes down through retire_pictures, by 'the photo judge'
--    with the judge's why, under the same guard (the photo step's and the dig's own picks).
-- 2. public.set_action_photo: only puts a team's action photo back up (game_photos.py, when the newer one fails to save),
--    and clears its take-down. Taking one down is retire_pictures.
-- 3. public.retire_own_event_photos goes: the photo step calls retire_pictures.
--
-- Roll back: re-run 20261122172013_photo_judge.sql's 2, 20261202222149_action_photo_status.sql, and
-- 20261114204524_facebook_events_read_again.sql's 4.

-- 1.
create or replace function public.judge_photos(p_ids bigint[], p_verdict text, p_why text)
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  ids bigint[];
begin
  with judged as (
    update public.place_photos
       set judged = p_verdict, judged_why = left(p_why, 200)
     where id = any(p_ids) and proposed_by in ('event photos', 'the dig') and status = 'live'
    returning id)
  select coalesce(array_agg(id), '{}') into ids from judged;
  if p_verdict = 'down' then
    perform public.retire_pictures(ids, 'the photo judge', coalesce(nullif(trim(p_why), ''), 'the photo judge said down'));
  end if;
  return cardinality(ids);
end
$$;
revoke all on function public.judge_photos(bigint[], text, text) from public, anon, authenticated;
grant execute on function public.judge_photos(bigint[], text, text) to watch, service_role;

-- 2.
create or replace function public.set_action_photo(p_id bigint, p_status text)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.place_photos set status = 'live', retired_at = null, retired_by = null, retired_why = null
  where id = p_id and kind = 'action' and p_status = 'live' and status = 'retired'
$$;
revoke all on function public.set_action_photo(bigint, text) from public, anon, authenticated;
grant execute on function public.set_action_photo(bigint, text) to watch, service_role;

-- 3.
drop function public.retire_own_event_photos(bigint[]);
