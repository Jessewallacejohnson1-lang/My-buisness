-- Two Organizers' pages get the link to their own Facebook page (BP app town-feed 104; Jesse's yes 2026-12-28). On
-- 2026-12-06 two web searches found neither; each is the page that hosts the Organizer's Facebook events in our own
-- saved reads, and two agents' checks agreed on each. To undo, set links back to '[]'.
update public.town_pages set links = '[{"kind": "facebook", "url": "https://www.facebook.com/people/Run-Beer-Repeat-Saint-Cloud/61563801324375/"}]'::jsonb where town = 'st-joseph-mn' and slug = 'run-beer-repeat' and links = '[]'::jsonb;
update public.town_pages set links = '[{"kind": "facebook", "url": "https://www.facebook.com/PlayJindoMN"}]'::jsonb where town = 'st-joseph-mn' and slug = 'jindo-music-bingo' and links = '[]'::jsonb;
