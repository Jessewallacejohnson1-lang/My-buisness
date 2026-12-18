-- BP app town-feed 93: a school's sports meet nearby is for that school's followers, as a game is for its teams'.
--
-- The league reader gave each meet, tournament, invite and showcase to everyone, with no school on it, and a
-- school's own Bound copy turned public when the league's row joined it (apply_judged: public when any mention
-- is). So a neighbour who follows no school saw them: 7 of the 81 Events in the Town feed's list on 2026-12-17.
-- read_events.games() now marks them (same change); the writer sends no mark to a row already public, so the
-- rows already in the app get theirs here. Jesse's yes, 2026-12-18.
--
-- Left for everyone, as the reader leaves them: section and state meets (none is listed today), and what is no
-- sport (a concert, Math League, Knowledge Bowl, Speech).
--
-- Only the mark and the school change: no trigger on club_events tells anyone about either.

-- The league's own rows: no school on them yet.
update public.club_events e
set followers_only = true, activity_team = coalesce(e.activity_team, t.team)
from (values ('Sartell High School', 'sartell'), ('Cathedral High School', 'cathedral'), ('Apollo High School', 'apollo'),
             ('Royalton High School', 'royalton'), ('Holdingford High School', 'holdingford'),
             ('Kimball Area High School', 'kimball')) as t(school, team)
where e.source_name = t.school and e.kind = 'event' and e.source_uid like 'mshsl:meet:%'
  and e.event_date >= date '2026-12-18' and not e.followers_only
  and e.title !~* '\m(section|state|true team|championships?|playoffs?)\M';

-- Four of a school's own Bound rows the league's mention had made public; each has its school already.
update public.club_events
set followers_only = true
where id in ('e72954f0-1903-4d9b-b4e2-e898d1f25750',   -- CLC Dance Team (Sartell), Dec 22
             'dcd82b66-ce77-423f-92eb-d1ca45ca1395',   -- Cathedral Christmas Basketball Classic, Dec 28
             '66d5f0e6-c5d6-4aa7-b590-b1a652c0eb80',   -- Cathedral Boys Hockey Tournament, Dec 29
             'a1d3607e-b133-4ecf-b8b9-6e2ac6728b60')   -- Wrestling Quad (Apollo), Jan 12
  and activity_team is not null and not followers_only;
