-- Fixes, 2026-12-09 morning report. Jesse: yes (2026-12-09).

-- Jindo Music Bingo Night, Dec 19: its Facebook post says family-friendly (the feed judges split).
update public.club_events set ages = 'Families'
where id = 'bb4ad696-3da9-4fc5-a901-da3d69ebe724';

-- Eastview High School Dance Invitational, Dec 12: no place. Its Bound page gives Eastview High School,
-- ending at 3:15 PM.
update public.club_events set location = 'Eastview High School', end_at = '2026-12-12 15:15:00-06'
where id = '5cf71c99-2fcb-4825-b527-a63f0c51948b';
