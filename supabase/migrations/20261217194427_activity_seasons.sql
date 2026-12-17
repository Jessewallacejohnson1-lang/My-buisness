-- When each school activity's season starts and how to sign up, one row per school year, so an
-- activity's page says "Starts Mon, Apr 5" with Sign up, else "Check back in the spring", and next
-- year's check never writes over this year's (BP app school-feed 04/05; Jesse's yes 2026-12-17).
-- Agents fill it before each season: a value goes in only when two separate checks read the same
-- one from a school or league page, and `sources` keeps the page each value came from.
create table if not exists public.activity_seasons (
  activity_id       uuid not null references public.team_activities (id) on delete cascade,
  school_year       text not null check (school_year ~ '^\d{4}-\d{2}$'),        -- '2026-27'
  season            text not null check (season in ('fall', 'winter', 'spring', 'summer', 'all year')),
  starts            date,                     -- first practice, rehearsal or meeting
  signup_opens      date,
  signup_by         date,
  signup_url        text,
  preseason_meeting timestamptz,
  sources           jsonb not null default '{}'::jsonb,  -- {"starts": "<url>", "signup_by": "<url>", ...}
  checked_at        timestamptz not null default now(),
  primary key (activity_id, school_year),
  check (signup_by is null or signup_opens is null or signup_by >= signup_opens)
);

alter table public.activity_seasons enable row level security;
drop policy if exists "read activity seasons" on public.activity_seasons;
create policy "read activity seasons" on public.activity_seasons for select to anon, authenticated using (true);
grant select on public.activity_seasons to anon, authenticated;
