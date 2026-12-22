-- One retire for every picture (BP app agent-architecture 25). Publishing already goes through one save
-- (sources/scripts/place_photos.save_picture); taking a picture down was done 8 ways and 212 of 222 retired pictures
-- said nothing about why. From here a take-down is public.retire_pictures, called by place_photos.retire(): it marks
-- the rows retired and says when, by whom and why. What shows instead is unchanged: event_picture and place_picture
-- read only live rows, so the card falls back as before.
--
-- Guards, the union of today's three doors (judge_photos, retire_own_event_photos, set_action_photo): the Watch key
-- (role `watch`, the cloud routines; its role or its token's) takes down only a live pick of the photo step's or the
-- dig's, or a team's action photo; never another picture. The master key and a migration take down any live picture or decline a proposal.
-- A picture already down is left as it was; one put back up keeps its last take-down as history. Adds only. Apply
-- before the push that makes the morning's scripts call it (sources/scripts/place_photos.retire).
--
-- Roll back: first 20261222051958_pictures_retire_one_way.sql's (its functions call this one); then drop function public.retire_pictures(bigint[], text, text); alter table public.place_photos
-- drop column retired_at, drop column retired_by, drop column retired_why.

alter table public.place_photos
  add column retired_at timestamptz,
  add column retired_by text,
  add column retired_why text;
comment on column public.place_photos.retired_at is 'When the picture was taken down (public.retire_pictures). Null: never, or before 2026-12-22.';
comment on column public.place_photos.retired_by is 'Who took it down: the morning step or skill (event photos, game photos, the photo judge, place-photos, event-photos, news-desk), or by hand.';
comment on column public.place_photos.retired_why is 'Why it was taken down, in a few words.';

create or replace function public.retire_pictures(p_ids bigint[], p_by text, p_why text)
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  n int;
begin
  if coalesce(trim(p_by), '') = '' or coalesce(trim(p_why), '') = '' then
    raise exception 'a picture comes down with who and why';
  end if;
  update public.place_photos
     set status = 'retired', retired_at = now(), retired_by = left(trim(p_by), 60), retired_why = left(trim(p_why), 200)
   where id = any(p_ids) and status in ('live', 'proposed')
     and ('watch' not in (current_setting('role'),
                          coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb->>'role')
          or (status = 'live' and (proposed_by in ('event photos', 'the dig') or kind = 'action')));
  get diagnostics n = row_count;
  return n;
end
$$;
revoke all on function public.retire_pictures(bigint[], text, text) from public, anon, authenticated;
grant execute on function public.retire_pictures(bigint[], text, text) to watch, service_role;
