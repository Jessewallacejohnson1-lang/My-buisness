-- The Review queue names who started every waiting Group (BP app break-it 56). The app read waiting Groups from the
-- clubs table and each starter through get_neighbor, which answers nothing for someone the caller can't find
-- (private.findable): a banned starter, one the reviewer blocked or who blocked the reviewer. Those rows said
-- "A neighbor" with a blank picture, and they are the starters the reviewer most needs to see.
--
-- list_held_groups() is list_held() for Groups: each waiting Group with the columns its row reads, and its starter's
-- first name and photo from private.post_poster, as list_held sends a post's poster. The admin alone; anyone else
-- gets none, and signed out may not ask. It only adds: no table or row changes.
create function public.list_held_groups()
returns table (id uuid, submitted_by uuid, status text, name text, host text, schedule text, location text, vibe text,
               description text, expectations text, created_at timestamptz, image_url text, kind text, kind2 text,
               private boolean, starter jsonb)
language sql
stable
security definer
set search_path = ''
as $$
  select c.id, c.submitted_by, c.status, c.name, c.host, c.schedule, c.location, c.vibe, c.description, c.expectations,
         c.created_at, c.image_url, c.kind, c.kind2, c.private,
         -- Null when the starter's account is gone, or the Group came from the town's list.
         case when s.poster is not null then
           jsonb_build_object('name', nullif(split_part(s.poster ->> 'name', ' ', 1), ''), 'photo', s.poster -> 'photo')
         end
  from public.clubs c
  cross join lateral (select private.post_poster(c.submitted_by, null) as poster) s
  where public.is_admin() and c.status = 'pending'
  order by c.created_at desc
$$;
revoke execute on function public.list_held_groups() from public, anon;
grant execute on function public.list_held_groups() to authenticated;
