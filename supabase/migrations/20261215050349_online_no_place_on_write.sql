-- An "Online" Event is at no one place from its first write (BP app first-look 13). The morning spots step set it
-- only for Events from that day on, so one found on its own evening kept the column's false: its page's Map searched
-- Apple Maps for "Online". Every writer goes through here: the morning writer, a neighbour's post, an edit. A row
-- with a spot keeps it.
create or replace function private.online_is_no_place() returns trigger
language plpgsql set search_path = '' as $$
begin
  if new.location ~* '^\s*online\s*$' and new.lat is null then
    new.no_place := true;
  end if;
  return new;
end
$$;
create trigger online_is_no_place before insert or update of location on public.club_events
  for each row execute function private.online_is_no_place();
