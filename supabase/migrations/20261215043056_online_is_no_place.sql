-- An "Online" Event is at no one place (BP app first-look 13). These rows were written after that day's spots step had
-- run (three on their own day), so no morning reached them and they kept the column's default false: the page's Map
-- searched Apple Maps for "Online". Sets a flag only.
update public.club_events set no_place = true
 where location ~* '^\s*online\s*$' and not no_place and lat is null;
