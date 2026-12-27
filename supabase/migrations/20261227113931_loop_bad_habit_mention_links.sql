-- Town data loop 630 (BP app town-data-loop, 2026-12-27): three Bad Habit Brewing Events' mentions link
-- badhabitbrewing.com, a site that does not exist; the brewery's calendar is badhabitbeer.com/events. Touches a row
-- only while it still holds the bad link, and none whose Event already has the right one.
update public.event_mentions m
   set source_url = 'https://www.badhabitbeer.com/events'
 where m.source_url = 'https://badhabitbrewing.com'
   and m.source_name = 'Bad Habit Brewing'
   and m.event_id in ('4f138db2-1c7e-4c2a-a970-4afc46f62c3c', 'a3831a11-62d7-4c99-b3c0-424bdbf0f1ea',
                      '386dd848-9d3b-4b34-9243-5c1e2acd04e8')
   and not exists (select 1 from public.event_mentions o
                    where o.event_id = m.event_id and o.source_name = m.source_name
                      and o.source_url = 'https://www.badhabitbeer.com/events');
