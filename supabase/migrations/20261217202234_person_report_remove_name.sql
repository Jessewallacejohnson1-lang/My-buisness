-- BP app launch-ready 38: the Review queue's Remove on a reported person also resets a bad name (Jesse, 2026-12-15
-- 11 PM: "Remove also resets a bad name"; 2026-12-16 1:40 PM: "I agree with all the database function changes").
--
-- public.settle_person_report  20261215190049_report_a_person.sql's line for line (the live one, read 2026-12-17), but
--                              Remove also sets the name shown to "Neighbor" (the app's word for a person,
--                              FollowingPage) and clears the first and last name Search finds people by, so the bad
--                              name is neither shown nor found. Its arguments don't change, so it is replaced in place.
--
-- Roll back: put settle_person_report back from 20261215190049_report_a_person.sql.

create or replace function public.settle_person_report(p_person uuid, p_remove boolean)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then
    raise exception 'admins only' using errcode = '42501';
  end if;
  if p_remove then
    update public.town_profiles p
    set avatar_url = null, bio = null, display_name = 'Neighbor', first_name = null, last_name = null
    where p.user_id = p_person;
  end if;
  update private.person_reports r set resolved_at = now() where r.person_id = p_person and r.resolved_at is null;
end;
$$;
