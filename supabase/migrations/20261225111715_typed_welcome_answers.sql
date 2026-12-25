-- Onboarding ticket 73 (BP app docs/plans/onboarding/issues/73-typed-welcome.md): onboarding's typed pages ask
-- for a gender with four answers and for a color. Jesse's yes: 2026-12-24, "i give my yes to all" on mock v6.
--
-- 1. town_profiles.gender: its check (20261108182919_onboarding_gender.sql's, town_profiles_gender_check live)
--    widens from Female and Male to Female, Male, Nonbinary and Not listed ('other'). It only widens: every row
--    that passed still passes. An Event marked for women or for men (club_events.for_gender) leans to a
--    Nonbinary or Not listed neighbour as to one who skipped (private.gender_lean gives 0), and Insights counts
--    them outside its women and men shares.
-- 2. town_profiles.color: the color a neighbour picked, one of onboarding's nine by its lowercase name; null is
--    none. Private like the birthday and the gender: town_profiles is read only by its own account and the
--    read-only ops role, and every function that reads someone else's row names its columns, so none returns
--    this one. Nothing reads it yet; the glass in your color is BP app backlog 133.
--
-- Apply this before the app change reaches main: until then a sign-up with a new answer is refused whole.
-- Undo: `alter table public.town_profiles drop column color`; the old gender check goes back only once no row
-- holds 'nonbinary' or 'other'.

alter table public.town_profiles drop constraint if exists town_profiles_gender_check;
alter table public.town_profiles add constraint town_profiles_gender_check
  check (gender in ('female', 'male', 'nonbinary', 'other'));

alter table public.town_profiles add column if not exists color text
  constraint town_profiles_color_check
  check (color in ('yellow', 'red', 'pink', 'violet', 'blue', 'sky', 'teal', 'green', 'silver'));
comment on column public.town_profiles.color is
  'The color picked in onboarding, by its lowercase name; null is none. Private to its own account (onboarding 73).';
