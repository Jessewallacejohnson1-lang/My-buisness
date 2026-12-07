-- CSB SJU Music, Libraries and Outdoor U show the shared CSB SJU logo, the very one the CSB SJU page shows (its
-- `csbsju-events` row): both picture checks found no mark of their own, only the college's (BP app business-accounts
-- 08; Jesse, 2026-12-06: "yes"). The same stored file, so all CSB SJU pages wear one logo in one look.
insert into public.place_photos (entry_id, town, url, source_url, position, status, kind, credit, hue, width, height)
select d.entry_id, l.town, l.url, l.source_url,
       coalesce((select max(p.position) + 1 from public.place_photos p where p.entry_id = d.entry_id), 0),
       'live', 'logo', l.credit, l.hue, l.width, l.height
from (values ('csbsju-music'), ('csbsju-libraries'), ('csbsju-outdoor-u')) d(entry_id)
cross join lateral (select * from public.place_photos x
                    where x.entry_id = 'csbsju-events' and x.kind = 'logo' and x.status = 'live'
                    order by x.position limit 1) l
where not exists (select 1 from public.place_photos o where o.entry_id = d.entry_id and o.kind = 'logo' and o.status = 'live');
