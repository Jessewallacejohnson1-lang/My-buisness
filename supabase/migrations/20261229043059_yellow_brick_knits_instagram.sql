-- Yellow Brick Knits' page links its Instagram too (Jesse, 2026-12-28: "yes"; BP app watch-every-place 73). Proven the
-- same person's: the painted house of its Facebook page, and its flyer naming Trudy Powell. Data only.
update public.town_pages
   set links = links || '[{"kind": "instagram", "url": "https://www.instagram.com/yellowbrickknits/"}]'::jsonb
 where town = 'st-joseph-mn' and slug = 'yellow-brick-knits' and not links @> '[{"kind": "instagram"}]'::jsonb;
