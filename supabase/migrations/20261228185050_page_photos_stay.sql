-- An Owner deletes their account: the logo and photos they gave their Place's page stay on it (BP app
-- docs/plans/business-accounts/issues/32-page-photos-outlive-the-owner.md).
--
--   clear_account_rows   also gives back the files of that person's own avatars folder that a Place shows now: its live
--                        photos and its logo. The delete-account edge function leaves every file it is given back, so
--                        it needs no change. A photo the Owner took off, or never saved, goes as before.
-- The file stays where it is, in a folder named by the id of an account that is gone; once no row names it, the
-- nightly sweep (20261226205221_unused_photos.sql) removes it.
-- Stories: tests/delete_account.test.mjs.
--
-- Roll back: clear_account_rows from 20261225202040_place_events_stay.sql.

-- From 20261225202040_place_events_stay.sql; the list it gives back is all that changed.
create or replace function public.clear_account_rows(p_user uuid)
returns text[]
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.pass_on_groups(p_user);
  with kept as (
    update public.club_events e
    set cancelled_at = case when e.as_place is null and e.as_page is null then coalesce(e.cancelled_at, now())
                            else e.cancelled_at end,
        image_url = null,
        place_entry_id = coalesce(e.place_entry_id, e.as_place)
    where e.submitted_by = p_user and e.kind = 'event' and e.status = 'approved'
      and e.event_date >= private.town_today()
      and (e.as_place is not null or e.as_page is not null
           or exists (select 1 from public.event_rsvps r where r.event_id = e.id and r.user_id <> p_user))
    returning e.id
  )
  delete from public.club_events e
  where e.submitted_by = p_user and e.id not in (select k.id from kept k);

  return array(select c.photo_path from private.chat_reports c
               where c.resolved_at is null and split_part(c.photo_path, '/', 1) = p_user::text
               union
               select f.path
               from (select substring(u.url from '/object/public/avatars/([^?#]+)') as path
                     from (select h.url from public.place_photos h where h.status = 'live'
                           union all select p.search_logo->>'url' from public.places p) u) f
               where split_part(f.path, '/', 1) = p_user::text);
end;
$$;
