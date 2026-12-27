-- The morning looks at every logo the app shows (BP app logo-cutouts 11; Jesse, 2026-12-27).
-- Each logo file is looked at once when it is new or changed, then again every 30 days, by two helpers on their own
-- (sources/scripts/logo_check.py). logo_looks remembers each look, by whose it is and the file's address: a
-- changed logo has another address, so it is new here. `settled`: Jesse has seen it and it stays, so it is never looked at again.
-- `tried_on`: the day the morning last looked for a better file for a team whose logo here is wrong or cut.
-- Adds only. Roll back: drop function public.take_logo_off(text, text, text); drop table public.logo_looks;

create table public.logo_looks (
  url       text not null,
  shows     text not null check (shows ~ '^(place|team|card):.+'),
  looked_on date not null,
  verdict   text not null check (verdict in ('ok', 'wrong', 'cut', 'unsure')),
  why       text,
  settled   boolean not null default false,
  tried_on  date,
  primary key (shows, url)
);

comment on table public.logo_looks is
  'What two helpers said of each logo file the app shows, and when (logo-cutouts 11). Only the morning job uses it.';

alter table public.logo_looks enable row level security;
revoke all on public.logo_looks from anon, authenticated;

grant select, insert, update on public.logo_looks to watch;
create policy "watch rows" on public.logo_looks to watch using (true) with check (true);

-- A place's logo two helpers call wrong comes off and its source is refused, as the take-down lines do by hand. The job
-- still can't edit logo_refused (a logo Jesse took down could come back): this only ever adds to it, and only while the
-- place still shows the logo that was looked at. True when it came off.
create function public.take_logo_off(p_entry_id text, p_logo_url text, p_source text)
returns boolean
language sql
security definer
set search_path = ''
as $$
  with off as (
    update public.places set search_logo = null, logo_url = null, logo_looked = null,
      logo_refused = case when p_source is null or p_source = any(logo_refused) then logo_refused
                          else array_append(logo_refused, p_source) end
    where entry_id = p_entry_id and logo_url = p_logo_url and not 'logo' = any(owner_set)
    returning 1)
  select exists (select 1 from off);
$$;
revoke all on function public.take_logo_off(text, text, text) from public, anon, authenticated;
grant execute on function public.take_logo_off(text, text, text) to watch, service_role;
