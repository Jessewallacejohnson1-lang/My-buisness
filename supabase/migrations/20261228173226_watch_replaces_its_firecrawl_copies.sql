-- The morning job (the watch role) saves District 742's three calendars to place-sources/firecrawl-reads/, a new copy
-- over the old. Storage writes an overwrite as an insert that may update, and watch had no update, so every save failed
-- (BP app watch-every-place 70). Jesse's yes, 2026-12-28. The policy keeps it to that one folder: the table's other
-- files stay closed to watch, as row security lets through only what a policy names.
grant update on storage.objects to watch;

create policy "watch replaces its firecrawl copies" on storage.objects for update to watch
  using (bucket_id = 'place-sources' and name like 'firecrawl-reads/%')
  with check (bucket_id = 'place-sources' and name like 'firecrawl-reads/%');
