-- BP app break-it 34: a day's limit on new photo files, and a nightly sweep of the files nothing names.
--
-- An account could put any number of pictures in its own folder of avatars, event-images and chat-photos. The first
-- two give every file a public link, so BlockParty was free picture hosting; nothing counted the files, and nothing
-- removed one that never joined a post, a profile, a Group, a Place page or a message.
--
--   private.photo_room(bucket)     true while the caller has room left today in that bucket. One restrictive upload
--                                  rule asks it.
--   public.unused_photos(limit)    the files in those three buckets, older than 48 hours, that no row names. Read-only.
--   private.wake_sweep_photos()    pg_cron's call, once a night, to the sweep-photos edge function, which removes what
--                                  unused_photos lists through the Storage API (SQL deletes on storage.objects are
--                                  refused).
--
-- The limits sit above any honest day (Start group, Edit group and Edit place show no words for a refused upload):
-- avatars 30 (10 checked profile saves a day, and an Owner's page), event-images 500 (a repeating Event copies its
-- photo to each date, 93 at most), chat-photos 300. A file the person deleted leaves the count: the limit is on files
-- kept, which is what hosting needs. Uploads sent at the same moment are each counted before the others land, so a
-- burst can pass the limit by as many as were in flight: a few files, not a way around it.
-- 48 hours, not 24: a send tried again after a failure does not upload its photo a second time.

-- 1. The day's limit. Uploads go only to the caller's own folder (each bucket's own rule), so the folder is the count.
create function private.photo_room(p_bucket text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select (select count(*) from storage.objects o
          where o.bucket_id = p_bucket
            and o.name like (select auth.uid())::text || '/%'
            and o.created_at > now() - interval '24 hours')
       < case p_bucket when 'avatars' then 30 when 'event-images' then 500 else 300 end
$$;
revoke execute on function private.photo_room(text) from public, anon;
grant execute on function private.photo_room(text) to authenticated;

create policy "a day's photos have a limit" on storage.objects
  as restrictive for insert to authenticated
  with check (bucket_id not in ('avatars', 'event-images', 'chat-photos') or private.photo_room(bucket_id));

-- 2. What nothing names. `said` is every text that can hold a file's link or path: a new column that can must join
-- it, or the sweep removes its files (supabase/tests/unused_photos.test.mjs has one story for each kind of row). A
-- jsonb column gives every string in it, so a new key needs no change here. A reading that is over names nothing. A
-- post or Event names its photos whatever its status: one taken out can be put back, and must come back whole.
-- In public because the edge function calls it as an rpc; only the service key may.
create function public.unused_photos(p_limit int default 500)
returns table (bucket text, name text)
language sql
stable
security definer
set search_path = ''
as $$
  with said as (
    select avatar_url as s from public.town_profiles
    union all select cover_url from public.town_profiles
    union all select avatar_url from private.person_reports
    union all select image_url from public.club_events
    union all select share_card_url from public.club_events
    union all select unnest(more_photos) from public.club_events
    union all select image_url from public.clubs
    union all select image_url from public.board_items
    union all select image_url from public.spotlights
    union all select logo_url from public.places
    union all select logo_url from public.teams
    union all select picture from public.town_pages
    union all select url from public.place_photos
    union all select '/object/public/chat-photos/' || photo_path from public.chat_messages
    union all select '/object/public/chat-photos/' || photo_path from private.chat_reports
    union all
    select j.v #>> '{}'
    from (select edit as d from private.profile_edits
          union all select edit from private.profile_checks where current
          union all select edit from private.group_edits
          union all select edit from private.group_edit_checks where current
          union all select search_logo from public.places
          union all select follow_spot from public.places
          union all select follow_spot from public.town_pages) e
    cross join lateral jsonb_path_query(e.d, 'strict $.** ? (@.type() == "string")') as j(v)
  ), named as (
    select distinct substring(s from '/object/public/((?:avatars|event-images|chat-photos)/[^?#]+)') as file
    from said
    where s like '%/object/public/%'
  )
  select o.bucket_id, o.name
  from storage.objects o
  where o.bucket_id in ('avatars', 'event-images', 'chat-photos')
    and o.created_at < now() - interval '48 hours'
    and not exists (select 1 from named n where n.file = o.bucket_id || '/' || o.name)
  order by o.created_at
  limit p_limit
$$;
revoke execute on function public.unused_photos(int) from public, anon, authenticated;
grant execute on function public.unused_photos(int) to service_role;

-- 3. Once a night, 3:20 AM in the town (9:20 UTC). The function waits on Storage, so the job waits 90 s for it, as
-- town-files' does.
create function private.wake_sweep_photos()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_status int;
  v_body text;
begin
  perform extensions.http_set_curlopt('CURLOPT_TIMEOUT', '90');
  select r.status, r.content into v_status, v_body
  from extensions.http(('POST', 'https://lxdgwhvqjqmqliobwjpi.supabase.co/functions/v1/sweep-photos',
    array[extensions.http_header('User-Agent', 'BlockPartyBot/1.0 (+https://blockpartystjoe.com)')],
    'application/json', '{}')::extensions.http_request) r;
  if v_status not between 200 and 299 then
    raise exception 'sweep-photos answered %: %', v_status, left(v_body, 200);
  end if;
end;
$$;
revoke execute on function private.wake_sweep_photos() from public;

select cron.schedule('sweep-photos', '20 9 * * *', $$select private.wake_sweep_photos()$$);
