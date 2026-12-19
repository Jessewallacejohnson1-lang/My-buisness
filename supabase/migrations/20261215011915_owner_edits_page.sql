-- An Owner fills in and edits their Place's page (BP app docs/plans/business-accounts, ticket 17). Jesse's yes,
-- 2026-12-12 and 2026-12-13: one function a linked Owner calls to save the Place's photos, logo, About, kind, hours,
-- phone and links, live at once, and a mark on each part the Owner changed so the morning job and agents leave it.
-- Adds only: two columns, two functions, two triggers; no column or row removed.
--
-- The mark is `places.owner_set`, the parts the Owner changed ('photos', 'logo', 'about', 'category', 'hours', 'phone',
-- 'links'). Every other write keeps those parts as they are, whoever makes it (the watch key, the service key, a
-- skill's SQL): the triggers below put the old value back, and a new photo for that Place is not added. To clear a
-- mark by hand, in one transaction: select set_config('bp.owner_edit', 'on', true); update public.places set
-- owner_set = '{}' where entry_id = '<entry>';

alter table public.places add column if not exists phone text;
alter table public.places add column if not exists owner_set text[] not null default '{}';

-- An Owner's photo or logo is a file they sent to their own folder of the public avatars bucket (folder-scoped
-- already), or a photo the Place already had.
create or replace function private.own_file(p_url text)
returns boolean
language sql
stable
set search_path = ''
as $$
  select p_url like 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/avatars/' || auth.uid()::text || '/%'
$$;

-- The phone the Edit page starts with: the one the Owner set, else the registry's. Only for the Place's Owner.
create or replace function public.place_phone(p_entry text)
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select case when public.runs_place(p_entry) then
    coalesce((select p.phone from public.places p where p.entry_id = p_entry limit 1),
             (select f.phone from public.place_facts f where f.entry_id = p_entry))
  end
$$;

-- Saves what the Owner changed: p_changes holds only the parts changed, each as the page reads it:
--   photos   ["https://…", …], cover first        logo     "https://…" (null takes it off)
--   about    "…" ("" takes it off)                category "Brewery" ("" takes it off)
--   hours    {"sun": [["13:00","19:00"]], …}       phone    "(320) 271-3108"
--   links    [{"kind": "website", "url": "https://…"}, …]
-- Anyone but a linked Owner of the Place is refused (42501).
create or replace function public.edit_place(p_entry text, p_changes jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  parts constant text[] := array['photos', 'logo', 'about', 'category', 'hours', 'phone', 'links'];
  changed text[];
  photo text;
  i int := 0;
  kept bigint;
begin
  if not public.runs_place(p_entry) then
    raise exception 'not your place' using errcode = '42501';
  end if;
  if jsonb_typeof(p_changes) <> 'object' then
    raise exception 'changes must be an object' using errcode = '22023';
  end if;
  changed := array(select k from jsonb_object_keys(p_changes) k where k = any(parts));
  if p_changes ? 'hours' and jsonb_typeof(p_changes->'hours') <> 'object' then
    raise exception 'hours must be an object' using errcode = '22023';
  end if;
  if p_changes ? 'links' and jsonb_typeof(p_changes->'links') <> 'array' then
    raise exception 'links must be a list' using errcode = '22023';
  end if;
  if p_changes ? 'logo' and jsonb_typeof(p_changes->'logo') = 'string' and not private.own_file(p_changes->>'logo') then
    raise exception 'logo must be your own file' using errcode = '22023';
  end if;
  if p_changes ? 'photos' and jsonb_typeof(p_changes->'photos') <> 'array' then
    raise exception 'photos must be a list' using errcode = '22023';
  end if;

  perform set_config('bp.owner_edit', 'on', true);

  update public.places p set
    about = case when p_changes ? 'about' then nullif(btrim(p_changes->>'about'), '') else p.about end,
    category = case when p_changes ? 'category' then nullif(btrim(p_changes->>'category'), '') else p.category end,
    hours = case when p_changes ? 'hours' then p_changes->'hours' else p.hours end,
    phone = case when p_changes ? 'phone' then nullif(btrim(p_changes->>'phone'), '') else p.phone end,
    links = case when p_changes ? 'links' then
              coalesce((select jsonb_agg(jsonb_build_object('kind', l->>'kind', 'url', btrim(l->>'url')))
                        from jsonb_array_elements(p_changes->'links') l
                        where l->>'kind' in ('website', 'facebook', 'instagram') and btrim(coalesce(l->>'url', '')) <> ''),
                       '[]'::jsonb)
            else p.links end,
    search_logo = case when not p_changes ? 'logo' then p.search_logo
                       when jsonb_typeof(p_changes->'logo') <> 'string' then null
                       else coalesce(p.search_logo, '{"hue": 0, "chroma": false}'::jsonb)
                            || jsonb_build_object('url', p_changes->>'logo') end,
    owner_set = array(select distinct unnest(p.owner_set || changed) order by 1)
  where p.entry_id = p_entry;

  if p_changes ? 'photos' then
    -- The Place's own photos (not an Event's, a News item's or a game's) step aside, then come back in the new order;
    -- one not in the list stays retired. A new one is added.
    update public.place_photos set status = 'retired'
      where entry_id = p_entry and status = 'live' and kind = 'photo' and event_id is null and news_id is null;
    for photo in select value from jsonb_array_elements_text(p_changes->'photos') loop
      select max(id) into kept from public.place_photos
        where entry_id = p_entry and url = photo and kind = 'photo' and event_id is null and news_id is null;
      if kept is not null then
        update public.place_photos set status = 'live', position = i where id = kept;
      elsif private.own_file(photo) then
        insert into public.place_photos (entry_id, url, source_url, position, status, kind, proposed_by)
        values (p_entry, photo, '', i, 'live', 'photo', 'owner');
      else
        raise exception 'photo must be your own file' using errcode = '22023';
      end if;
      i := i + 1;
    end loop;
  end if;
end
$$;

revoke execute on function public.edit_place(text, jsonb), public.place_phone(text) from public, anon;
grant execute on function public.edit_place(text, jsonb), public.place_phone(text) to authenticated;
revoke execute on function private.own_file(text) from public, anon;
grant execute on function private.own_file(text) to authenticated;

-- What the Owner set stays: any other write puts the old value back.
create or replace function private.keep_owner_set()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if cardinality(old.owner_set) = 0 or current_setting('bp.owner_edit', true) = 'on' then
    return new;
  end if;
  new.owner_set := old.owner_set;
  if 'about' = any(old.owner_set) then new.about := old.about; end if;
  if 'category' = any(old.owner_set) then new.category := old.category; end if;
  if 'hours' = any(old.owner_set) then new.hours := old.hours; end if;
  if 'phone' = any(old.owner_set) then new.phone := old.phone; end if;
  if 'links' = any(old.owner_set) then new.links := old.links; end if;
  if 'logo' = any(old.owner_set) then new.search_logo := old.search_logo; end if;
  return new;
end
$$;

drop trigger if exists keep_owner_set on public.places;
create trigger keep_owner_set before update on public.places
  for each row execute function private.keep_owner_set();

-- The Place's own photos once the Owner set them: no new one is added and none is changed, but by the Owner.
create or replace function private.keep_owner_photos()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if current_setting('bp.owner_edit', true) = 'on' or new.kind <> 'photo' or new.event_id is not null
     or new.news_id is not null
     or not exists (select 1 from public.places p where p.entry_id = new.entry_id and 'photos' = any(p.owner_set)) then
    return new;
  end if;
  return case when tg_op = 'INSERT' then null else old end;
end
$$;

drop trigger if exists keep_owner_photos on public.place_photos;
create trigger keep_owner_photos before insert or update on public.place_photos
  for each row execute function private.keep_owner_photos();
