-- The morning's logo check also looks at a town page's logo (a school's, the City's), which the onboarding schools step
-- shows (BP app logo-cutouts 13). The job's own login reads the pages and changes nothing.
-- Adds only. Roll back: drop policy "watch rows" on public.town_pages; revoke select on public.town_pages from watch;
grant select on public.town_pages to watch;
create policy "watch rows" on public.town_pages for select to watch using (true);
