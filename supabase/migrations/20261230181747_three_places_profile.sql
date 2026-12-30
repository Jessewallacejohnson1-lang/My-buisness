-- The profile of the three Places Jesse asked for on 2026-12-30 ("add these three places to the app the paramount in
-- st. cloud avon folk school and ledge aplatheater"; BP app source-registry, A new place or page in the app): each
-- one's About, its Facebook and Instagram pages and its Apple Maps place id. Two-checks (rule `both`) agreed on every
-- About and link: each fact is on the place's own site, each social page is linked from its own home page; no split.
-- The Apple ids are apple_maps.py match's: the same name, 7 to 130 m from our spot. Data only; three rows.

update public.places
   set about = $txt$Paramount Center for the Arts is a nonprofit arts centre in downtown St. Cloud, in a theatre built in 1921. Under one roof it has an 800-seat historic stage, working visual arts studios, rotating gallery exhibitions and a gift shop with work from more than 80 local and regional artists. Its stage brings live theatre, local productions, and national music and comedy acts, and it runs art classes and community programs.$txt$,
       links = '[{"kind": "website", "url": "https://paramountarts.org/"}, {"kind": "facebook", "url": "https://www.facebook.com/paramountartsmn/"}, {"kind": "instagram", "url": "https://www.instagram.com/paramountartsmn/"}]'::jsonb,
       apple_place_id = coalesce(apple_place_id, 'I3746497F4238F514')  -- Paramount Center for the Arts, 7 m from our spot
 where entry_id = 'paramount-center-for-the-arts' and source = 'registry';

update public.places
   set about = $txt$The Ledge Amphitheater is an outdoor venue in Waite Park, set between two quarries, with room for up to 6,000 guests. It hosts national and local events: concerts, comedians, movies in the park, vendor shows and community events. A wooded walking path south of the park overlooks its main quarry, Transformer Quarry.$txt$,
       links = '[{"kind": "website", "url": "https://www.theledgeamp.com/"}, {"kind": "facebook", "url": "https://www.facebook.com/TheLedgeAmp"}, {"kind": "instagram", "url": "https://www.instagram.com/theledgeamp/"}]'::jsonb,
       apple_place_id = coalesce(apple_place_id, 'IC7396DA4F431EEB0')  -- The Ledge Amphitheater, 28 m from our spot
 where entry_id = 'the-ledge-amphitheater' and source = 'registry';

update public.places
   set about = $txt$Avon Hills Folk School is a nonprofit in the Avon Hills that teaches traditional skills and crafts in hands-on, non-competitive courses, from botanical dyeing and Norwegian rosemaling to timber framing. It also runs youth programs, an Artists and Makers Camp and community gatherings such as its maple syrup tasting and pancake feed. The school is on land the Schellinger family has kept since 1969.$txt$,
       links = '[{"kind": "website", "url": "https://avonhillsfolkschool.org/"}, {"kind": "facebook", "url": "https://www.facebook.com/avonhillsfolkschool"}, {"kind": "instagram", "url": "https://www.instagram.com/avonhillsfolkschool/"}]'::jsonb,
       apple_place_id = coalesce(apple_place_id, 'IB609E23F1683D86E')  -- Avon Hills Folk School, 130 m from our spot
 where entry_id = 'avon-hills-folk-school' and source = 'registry';
