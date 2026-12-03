-- The morning's game photos step (sources/scripts/game_photos.py keep, BP app game-card 41) retires a team's live
-- action photo when a newer one both helpers said yes to replaces it, and puts it back when the newer file turns out to
-- be one already there. The Watch key's role may insert photos but update none, so this one door, for action rows
-- only, as public.judge_photos is for an Event's picture.
create or replace function public.set_action_photo(p_id bigint, p_status text)
returns void
language sql
security definer
set search_path = ''
as $$
  update public.place_photos set status = p_status
  where id = p_id and kind = 'action' and p_status in ('live', 'retired')
$$;

revoke all on function public.set_action_photo(bigint, text) from public, anon, authenticated;
grant execute on function public.set_action_photo(bigint, text) to watch, service_role;
