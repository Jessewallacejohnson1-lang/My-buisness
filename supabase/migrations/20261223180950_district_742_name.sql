-- District 742's posts wear District 742's name (BP app news 04; Jesse, 2026-12-23: "this is listed under
-- Kennedy Community School. That is wrong. It should be District 742").
--
-- The social watch's page list filed the district's Facebook (isd742.org) and Instagram (schooldistrict742)
-- under Kennedy Community School from 2026-10-22, and Kennedy's news page shows the district's "742 News" board,
-- so every district post and story was written as Kennedy's. The list and the reader are fixed in this commit;
-- this renames what they already wrote. Data only: no table, column or function changes.

-- The place goes by the name neighbours use; the registry keeps the long one as another name.
update public.places set name = 'District 742' where entry_id = 'st-cloud-area-school-district-742';

-- Kennedy has no Facebook or Instagram of its own: the two on its page were the district's.
update public.places
set links = (select coalesce(jsonb_agg(l), '[]'::jsonb) from jsonb_array_elements(links) l
             where l->>'url' not ilike '%facebook.com/isd742.org%' and l->>'url' not ilike '%instagram.com/schooldistrict742%')
where entry_id = 'kennedy-community-school';

-- News: the district's posts and its board's stories.
update public.board_items
set source_name = 'District 742', place_entry_id = 'st-cloud-area-school-district-742'
where source_name = 'Kennedy Community School'
  and (source_url ilike 'https://www.facebook.com/isd742.org/%'
       or source_url ilike 'https://www.instagram.com/%'
       or source_url like '%/~board/742-news-st-cloud-area-school-district-742-516/%');

-- Events the district posted keep their key under its name, so the next read updates them and adds no copy.
update public.club_events set source_name = 'District 742'
where source_name = 'Kennedy Community School'
  and (source_url ilike 'https://www.facebook.com/isd742.org/%' or source_url ilike 'https://www.instagram.com/%');

update public.event_mentions set source_name = 'District 742'
where source_name = 'Kennedy Community School'
  and (source_url ilike 'https://www.facebook.com/isd742.org/%' or source_url ilike 'https://www.instagram.com/%');

-- The two still to come happen at Apollo and at Tech, not at Kennedy (their own place lines say so).
update public.club_events set place_entry_id = 'apollo-high-school', lat = 45.57013, lng = -94.21069
where id = '96888240-d534-43b6-ac95-80e9106526f3' and place_entry_id = 'kennedy-community-school';
update public.club_events set place_entry_id = 'tech-high-school'
where id = '7e0703c2-a02f-4d08-86ab-b19bad5205ca' and place_entry_id = 'kennedy-community-school';
