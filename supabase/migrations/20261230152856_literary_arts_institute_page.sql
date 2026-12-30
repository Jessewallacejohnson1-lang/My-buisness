-- CSB SJU Literary Arts Institute gets its own College page, like CSB SJU Music (BP app docs/plans/backlog, ticket 161; Jesse,
-- 2026-12-30: "yes"). Its Events (Colson Whitehead, Apr 1) arrive under this name, which no page carried, so their host opened
-- nothing. The siblings' photo and the shared CSB SJU logo, the same stored files. Two blind checks agreed on each part below;
-- its site links no Instagram of its own. Data only.
insert into public.town_pages (town, slug, name, kind, source_name, picture, picture_kind, picture_credit, entry_id, links, about)
values ('st-joseph-mn', 'csbsju-literary-arts-institute', 'CSB SJU Literary Arts Institute', 'College', 'CSB SJU Literary Arts Institute',
        'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/st-joseph/csbsju-events/photo-774a7306de.webp',
        'photo', 'csbsju.edu', 'csbsju-literary-arts-institute',
        '[{"kind": "website", "url": "https://www.csbsju.edu/literary-arts-institute/"}, {"kind": "facebook", "url": "https://www.facebook.com/people/CSB-Literary-Arts-Institute/100064891568911/"}]'::jsonb,
        'The Literary Arts Institute brings nationally known authors to the College of Saint Benedict and Saint John''s University for public readings and talks, open to campus and the local community. Founded in 1997, it also mentors student writers and works with the Welle Book Arts Studio on letterpress printing and bookmaking.')
on conflict (town, slug) do nothing;

insert into public.place_photos (entry_id, town, url, source_url, position, status, kind, credit, hue, width, height)
select 'csbsju-literary-arts-institute', l.town, l.url, l.source_url, 0, 'live', 'logo', l.credit, l.hue, l.width, l.height
from (select * from public.place_photos x where x.entry_id = 'csbsju-events' and x.kind = 'logo' and x.status = 'live'
      order by x.position limit 1) l
where not exists (select 1 from public.place_photos o
                  where o.entry_id = 'csbsju-literary-arts-institute' and o.kind = 'logo' and o.status = 'live');

-- How the two checks answered.
insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split) values
  ('host_page', 'csbsju-literary-arts-institute|page_kind', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'csbsju-literary-arts-institute|about', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('host_page', 'csbsju-literary-arts-institute|links', 'both', '[true, true]'::jsonb, 0, 'true', false);
