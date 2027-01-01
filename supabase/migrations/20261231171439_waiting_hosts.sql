-- Who a new Event's card will say puts it on, before the Event is live (BP app watch-every-place 92): the check before it
-- shows (sources/scripts/event_check.py) holds an Event with no host, and has two helpers judge the host it would show.
-- The same picks as private.event_cards: the Group it was found for, else private.card_host; a game's venue is no host.
-- `at_venue`: the card has only the building to name. Read by the morning watch alone, and it writes nothing.
create function public.waiting_hosts(p_ids uuid[])
returns table (id uuid, host text, at_venue boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select e.id, coalesce(c.name, own.host, venue.host), c.name is null and own.host is null and venue.host is not null
  from public.club_events e
  left join public.clubs c on c.id = coalesce(e.club_id, private.event_group(e.source_name, e.place_entry_id, e.title))
  cross join lateral (
    select case when e.as_page is not null then (select pg.source_name from public.town_pages pg where pg.id = e.as_page)
                else e.source_name end as source,
           case when cardinality(e.team_ids) = 2 and e.sport is not null then null else e.place_entry_id end as place
  ) s
  cross join lateral (select private.card_host(public.meeting_board(e), s.source, null, e.as_place) ->> 'name' as host) own
  cross join lateral (select case when own.host is null
                                  then private.card_host(null, null, null, s.place) ->> 'name' end as host) venue
  where e.id = any (p_ids) and e.submitted_by is null
$$;
revoke execute on function public.waiting_hosts(uuid[]) from public, anon, authenticated;
grant execute on function public.waiting_hosts(uuid[]) to watch, service_role;
