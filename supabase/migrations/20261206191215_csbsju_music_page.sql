-- CSB SJU Music gets its own College page, like its five CSB SJU siblings (BP app docs/plans/business-accounts, ticket 08;
-- Jesse, 2026-12-06: "yes to all"). Its Events arrive under "CSB SJU Music" (registry `csbsju-music`), which no page or
-- Place carried, so their Host mark fell to the hall; now it opens this page, which lists them. The siblings' photo.
insert into public.town_pages (town, slug, name, kind, source_name, picture, picture_kind, picture_credit, entry_id)
values ('st-joseph-mn', 'csbsju-music', 'CSB SJU Music', 'College', 'CSB SJU Music',
        'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/st-joseph/csbsju-events/photo-774a7306de.webp',
        'photo', 'csbsju.edu', 'csbsju-music')
on conflict (town, slug) do nothing;
