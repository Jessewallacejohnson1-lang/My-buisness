-- Free Holiday Movies at Quarry Cinema (5627b2a7) runs Dec 24 and 25. quarrycinema.com: "December 24th & 25th:
-- A Christmas Story", "Showtime: 10am". Its two shows become the Event page's schedule (Jesse's "add", 2026-12-19),
-- and the Event is no longer all day: it has a start time.
insert into public.event_parts (event_id, title, starts_at, source_url, source_line)
select '5627b2a7-af25-4f83-a09a-6f4a2d122787', t, s::timestamptz,
       'https://www.quarrycinema.com/content/Free+Holiday+Movies',
       'December 24th & 25th: A Christmas Story. Showtime: 10am'
from (values ('Christmas Eve show', '2026-12-24 16:00+00'), ('Christmas Day show', '2026-12-25 16:00+00')) v(t, s)
where not exists (select 1 from public.event_parts p
                  where p.event_id = '5627b2a7-af25-4f83-a09a-6f4a2d122787' and p.starts_at = v.s::timestamptz);

update public.club_events set all_day = false
 where id = '5627b2a7-af25-4f83-a09a-6f4a2d122787' and start_time = '10 AM';
