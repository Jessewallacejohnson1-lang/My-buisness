-- Department: Schools and teams
-- Promise: Every team's logo is a picture that is still there.
-- From: school-search 03
--
-- Kennedy's page, its game cards and the Schools row showed no logo on 2026-11-11: the team's row still named a file
-- a logo redo had replaced. A team whose logo is one of our own stored pictures breaks it when Storage holds no file
-- by that name. Every team, not only the local ones: an opponent's logo is on the game card too.

-- == check
select t.id
from public.teams t,
     lateral (select split_part(t.logo_url, '/storage/v1/object/public/', 2) as path) u,
     lateral (select split_part(u.path, '/', 1) as bucket) b
where u.path <> ''
  and not exists (select 1 from storage.objects o
                  where o.bucket_id = b.bucket and o.name = substr(u.path, length(b.bucket) + 2))

-- == bad example
-- A team whose row names a logo file that Storage does not hold.
insert into public.teams (id, name, short_name, local, logo_url) values
  ('visitors', 'Visitors', 'Visitors', false,
   'https://example.supabase.co/storage/v1/object/public/places/teams/visitors/logo-0000000000.webp');
