-- The House's "This Week at The House" post (Instagram Dg5u9pnuIaC) streams two games Sun Dec 20: "12pm - SJU
-- Basketball, 2pm - CSB Basketball". The Event (2f6701c3) held only its 12 PM start; the 2 PM CSB game becomes a part,
-- with the SJU game beside it. Jesse's yes 2026-12-20 (morning report).
insert into public.event_parts (event_id, title, starts_at, ends_at, source_url, source_line)
select '2f6701c3-7354-47c2-88ad-2c0dfdc7afcf', p.title, p.starts_at, p.ends_at,
       'https://www.instagram.com/p/Dg5u9pnuIaC/', '12pm - SJU Basketball, 2pm - CSB Basketball'
from (values ('SJU Basketball vs Olivet', timestamptz '2026-12-20 12:00 America/Chicago', timestamptz '2026-12-20 14:00 America/Chicago'),
             ('CSB Basketball vs Penn College', timestamptz '2026-12-20 14:00 America/Chicago', timestamptz '2026-12-20 16:00 America/Chicago')) p(title, starts_at, ends_at)
where not exists (select 1 from public.event_parts e
                  where e.event_id = '2f6701c3-7354-47c2-88ad-2c0dfdc7afcf' and e.title = p.title);
