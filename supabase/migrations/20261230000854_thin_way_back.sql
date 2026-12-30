-- BP app thin-places 04, the way back (Jesse's yes, 2026-12-28: "one daily database job that brings hidden places
-- back"). A Thin place taken out (places.thin_at, thin-places 03) comes back by itself the morning after it gains an
-- approved Event still to come, a follower, an Owner, or a third of its 4 parts (photo, hours, About, logo), each read
-- as the morning report's Thin places line reads it (BP app .claude/skills/morning-report/health.py, PLACES and THIN).
-- It only empties thin_at: it never sets one, and touches no other column or row.
-- Roll back: select cron.unschedule('thin-way-back'); drop function private.thin_way_back();

create or replace function private.thin_way_back()
returns int
language sql
set search_path = ''
as $$
  with back as (
    update public.places pl set thin_at = null
     where pl.thin_at is not null
       and (exists (select 1 from public.club_events e
                     where e.place_entry_id = pl.entry_id and e.status = 'approved' and e.event_date >= current_date)
            or exists (select 1 from public.town_follows f where f.target_type = 'place' and f.target_id = pl.id)
            or exists (select 1 from public.place_claims c
                        where c.kind = 'place' and c.target = pl.entry_id and c.state = 'linked')
            or (exists (select 1 from public.place_photos p
                         where p.entry_id = pl.entry_id and p.status = 'live' and p.kind = 'photo'))::int
             + (exists (select 1 from jsonb_each(coalesce(pl.hours, '{}'::jsonb)) d
                         where jsonb_typeof(d.value) = 'array' and jsonb_array_length(d.value) > 0))::int
             + (coalesce(btrim(pl.about), '') <> '')::int
             + (pl.search_logo->>'url' is not null
                or exists (select 1 from public.place_photos p
                            where p.entry_id = pl.entry_id and p.status = 'live' and p.kind = 'logo'))::int >= 3)
    returning 1
  )
  select count(*)::int from back
$$;
revoke execute on function private.thin_way_back() from public;

-- 4:12 AM in St. Joseph (10:12 UTC; 5:12 in summer), before the morning report reads its Thin places line.
select cron.schedule('thin-way-back', '12 10 * * *', $$select private.thin_way_back()$$);
