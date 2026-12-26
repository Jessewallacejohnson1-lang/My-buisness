-- BP app break-it 33: a profile's photo, shown name and bio reached everyone with no check.
--
-- Posts, comments and Groups pass moderate-post's two readings before anyone sees them. A profile's three shown
-- fields were written straight to public.town_profiles by the app. Now a direct write from the app (any build of it)
-- is held back: the new name, photo or bio waits in private.profile_edits and the row keeps what it showed, until
-- moderate-post's `profile` mode reads it and both readings say yes.
--
--   private.profile_edits         a person's one waiting edit: {"display_name", "avatar_url", "bio"}, only the keys asked.
--   private.profile_checks        each reading of one, for the day's 10 and so only the edit that was read is written.
--   private.hold_profile_fields   the trigger on town_profiles. It runs as the caller: a write as `authenticated` or
--                                 `anon` is the app's own; a security-definer function's or the service role's is
--                                 trusted (the admin's Remove, apply_profile_edit) and drops any waiting edit.
--   private.park_profile          writes the waiting edit for the trigger (the app's roles can't touch the table).
--   public.my_profile_edit_waits  the app asks at launch whether an edit of yours still waits.
--   public.claim_profile_edit     moderate-post takes the waiting edit to read; {"limit": true} past 10 in 24 hours.
--   public.apply_profile_edit     both yes: writes it, if it is still the one waiting.
--   public.drop_profile_edit      a no: forgets it, if it is still the one waiting.
--   storage "avatars_update_own"  dropped: a file in `avatars` can no longer be written over, so a link that was
--                                 read can't show another picture. Every upload has its own name already.
--
-- A clear (no photo, no bio) goes through at once and takes that key out of the waiting edit. A photo link outside
-- the person's own `avatars` folder is neither written nor kept (no reader shows one).
--
-- Roll back: `drop trigger hold_profile_fields on public.town_profiles;` then drop the six functions and two tables
-- here, and re-create "avatars_update_own" from 20260929000000_schema.sql:1627.
-- Applied live only with Jesse's yes.

create table private.profile_edits (
  user_id uuid primary key references auth.users (id) on delete cascade,
  edit jsonb not null
);
alter table private.profile_edits enable row level security;
revoke all on private.profile_edits from public, anon, authenticated;

create table private.profile_checks (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  edit jsonb not null,
  at timestamptz not null default now(),
  current boolean not null default true
);
create index profile_checks_user_at_idx on private.profile_checks (user_id, at);
alter table private.profile_checks enable row level security;
revoke all on private.profile_checks from public, anon, authenticated;

-- The trigger's hand on the waiting edit: `p_set`'s keys are asked for, `p_clear`'s are asked for no more. A reading
-- under way is of an older edit from here on, so its yes writes nothing. Only your own edit is yours to ask for.
create function private.park_profile(p_user uuid, p_set jsonb, p_clear text[])
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if p_set = '{}'::jsonb and cardinality(p_clear) = 0 then return; end if;
  if p_set <> '{}'::jsonb and p_user is distinct from (select auth.uid()) then
    raise exception 'only your own profile' using errcode = '42501';
  end if;
  update private.profile_checks c set current = false where c.user_id = p_user and c.current;
  insert into private.profile_edits as e (user_id, edit) values (p_user, p_set)
  on conflict (user_id) do update set edit = (e.edit - p_clear) || excluded.edit;
  delete from private.profile_edits e where e.user_id = p_user and e.edit = '{}'::jsonb;
end;
$$;
revoke execute on function private.park_profile(uuid, jsonb, text[]) from public;
grant execute on function private.park_profile(uuid, jsonb, text[]) to anon, authenticated;

create function private.hold_profile_fields()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  v_set jsonb := '{}'::jsonb;
  v_clear text[] := '{}';
  v_name text;
  v_photo text;
  v_bio text;
  -- Only a link into the person's own avatars folder is ever shown (private.own_file's test, for this row's person).
  v_own boolean := new.avatar_url like 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/avatars/'
                                       || new.user_id::text || '/%';
begin
  -- Trusted: a security-definer function or the service role. What it writes is shown, and a waiting edit is dropped.
  if current_user not in ('authenticated', 'anon') then
    if tg_op = 'UPDATE' and (new.display_name, new.avatar_url, new.bio) is distinct from (old.display_name, old.avatar_url, old.bio) then
      perform private.park_profile(new.user_id, '{}'::jsonb, array['display_name', 'avatar_url', 'bio']);
    end if;
    return new;
  end if;

  if tg_op = 'INSERT' then
    -- The app's upsert: what this puts in the new row is what `excluded` carries into its update, so a held field
    -- takes the value the row shows now (none, for a new row), never null over a shown one.
    select p.display_name, p.avatar_url, p.bio into v_name, v_photo, v_bio
    from public.town_profiles p where p.user_id = new.user_id;
  else
    v_name := old.display_name; v_photo := old.avatar_url; v_bio := old.bio;
  end if;

  if new.display_name is distinct from v_name then
    if nullif(btrim(new.display_name), '') is null then
      if tg_op = 'UPDATE' then v_clear := array_append(v_clear, 'display_name'); end if;
    else
      v_set := v_set || jsonb_build_object('display_name', new.display_name);
      new.display_name := v_name;
    end if;
  end if;
  if new.avatar_url is distinct from v_photo then
    if new.avatar_url is null then
      if tg_op = 'UPDATE' then v_clear := array_append(v_clear, 'avatar_url'); end if;
    else
      -- A held field never reaches the row, so the row's own rules for it are kept here: only a real account
      -- asks for a photo or a bio (20261009230000, 20261025150000), and a bio is 150 letters at most.
      if not public.is_real_account() then
        raise exception 'permission denied: only a real account sets a profile photo' using errcode = '42501';
      end if;
      if v_own then v_set := v_set || jsonb_build_object('avatar_url', new.avatar_url); end if;
      new.avatar_url := v_photo;
    end if;
  end if;
  if new.bio is distinct from v_bio then
    if nullif(btrim(new.bio), '') is null then
      if tg_op = 'UPDATE' then v_clear := array_append(v_clear, 'bio'); end if;
    else
      if not public.is_real_account() then
        raise exception 'permission denied: only a real account sets a bio' using errcode = '42501';
      end if;
      if char_length(new.bio) > 150 then
        raise exception 'a bio is 150 letters at most' using errcode = '23514';
      end if;
      v_set := v_set || jsonb_build_object('bio', new.bio);
      new.bio := v_bio;
    end if;
  end if;

  perform private.park_profile(new.user_id, v_set, v_clear);
  return new;
end;
$$;

create trigger hold_profile_fields
before insert or update on public.town_profiles
for each row execute function private.hold_profile_fields();

-- The app's question at each launch: does an edit of mine still wait? (A check that got no answer, another phone's
-- save, an older build's.) Then it asks moderate-post to read it.
create function public.my_profile_edit_waits()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from private.profile_edits e where e.user_id = (select auth.uid()))
$$;
revoke execute on function public.my_profile_edit_waits() from public, anon;
grant execute on function public.my_profile_edit_waits() to authenticated;

-- moderate-post's claim on a person's waiting edit: the edit with its reading's number, which apply and drop ask
-- for; {"limit": true} when 10 were read in the last 24 hours; null with nothing waiting. The edit stays waiting, so
-- a reading that gets no answer can be asked again.
create function public.claim_profile_edit(p_user uuid)
returns jsonb
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_edit jsonb;
  v_check bigint;
begin
  perform pg_advisory_xact_lock(hashtextextended('claim_profile_edit:' || p_user::text, 0));
  select e.edit into v_edit from private.profile_edits e where e.user_id = p_user for update;
  if v_edit is null then
    return null;
  end if;
  if (select count(*) from private.profile_checks c where c.user_id = p_user and c.at > now() - interval '24 hours') >= 10 then
    return jsonb_build_object('limit', true);
  end if;
  update private.profile_checks c set current = false where c.user_id = p_user and c.current;
  insert into private.profile_checks (user_id, edit) values (p_user, v_edit) returning id into v_check;
  return v_edit || jsonb_build_object('check', v_check);
end;
$$;

-- Takes the reading `p_check` off the waiting edit when it is still the one waiting; false when a newer save, a
-- clear or a trusted write came while it was read.
create function private.close_profile_check(p_user uuid, p_check bigint)
returns boolean
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  perform pg_advisory_xact_lock(hashtextextended('claim_profile_edit:' || p_user::text, 0));
  update private.profile_checks c set current = false where c.id = p_check and c.user_id = p_user and c.current;
  if not found then
    return false;
  end if;
  delete from private.profile_edits e where e.user_id = p_user;
  return true;
end;
$$;
revoke execute on function private.close_profile_check(uuid, bigint) from public, anon, authenticated;

-- Both readings said yes: the edit is written, only the keys it asked. False when it is no longer the one waiting
-- (the caller then takes its photo down).
create function public.apply_profile_edit(p_user uuid, p_edit jsonb)
returns boolean
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if not private.close_profile_check(p_user, (p_edit->>'check')::bigint) then
    return false;
  end if;
  update public.town_profiles p
  set display_name = case when p_edit ? 'display_name' then p_edit->>'display_name' else p.display_name end,
      avatar_url = case when p_edit ? 'avatar_url' then p_edit->>'avatar_url' else p.avatar_url end,
      bio = case when p_edit ? 'bio' then p_edit->>'bio' else p.bio end
  where p.user_id = p_user;
  return found;
end;
$$;

-- A reading said no: the edit is forgotten. False when it is no longer the one waiting.
create function public.drop_profile_edit(p_user uuid, p_edit jsonb)
returns boolean
language sql
volatile
security definer
set search_path = ''
as $$
  select private.close_profile_check(p_user, (p_edit->>'check')::bigint)
$$;

revoke execute on function public.claim_profile_edit(uuid), public.apply_profile_edit(uuid, jsonb),
                           public.drop_profile_edit(uuid, jsonb) from public, anon, authenticated;
grant execute on function public.claim_profile_edit(uuid), public.apply_profile_edit(uuid, jsonb),
                          public.drop_profile_edit(uuid, jsonb) to service_role;

drop policy "avatars_update_own" on storage.objects;
