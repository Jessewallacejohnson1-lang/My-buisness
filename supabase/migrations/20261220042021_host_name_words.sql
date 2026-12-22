-- A shortened host name waits for proof too (BP app docs/plans/break-it, ticket 50; Jesse's yes to the live change,
-- Check-in 1). Break-it 01 held an ask only under a host's exact name, so "Lions Club" or "Lions Club of St Joseph"
-- still got a page at once and posted as the St. Joseph Lions Club. Now an ask waits for an agent's proof and Jesse's
-- Claim when every word of it is in one host's name, or every word of that host's name is in it (two words or more,
-- any order). A wrong hold only waits a night. Not caught: a changed word ("St Joe Lions").
--
-- Copied from the live function (20261219200410_organizer_host_proof.sql) with only that test changed. Roll back:
-- apply that definition again.

create or replace function public.publish_ask(p_id uuid, p_lat double precision default null,
                                              p_lon double precision default null)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  r public.place_proposals;
  v_slug text;
  v_target text;
  v_links jsonb;
  v_key text;
begin
  select * into r from public.place_proposals where id = p_id and state = 'open' for update;
  if r.id is null then return null; end if;
  v_key := private.name_key(r.name);
  if private.same_name(r.town, r.name) is not null then
    update public.place_proposals set state = 'declined', note = 'already here', decided_at = now() where id = p_id;
    return null;
  end if;
  -- A host Block Party already finds Events by, or a local school: the asker proves it first, for a Place too (its page
  -- posts under that name). Left open for an agent, who makes the page and links it as a waiting Claim for Jesse
  -- (decide_proposal; source-registry, "An owner asked for a page"). The app says it's waiting.
  -- The name, a shortening of it ("Lions Club"), or it with words added ("Lions Club of St Joseph") (break-it 50): every
  -- word of one inside the other, two words or more; a single word only when it is the whole name.
  if v_key <> '' and exists (
       select 1
       from (select private.name_key(e.source_name) from public.club_events e
             union select private.name_key(s.name) from public.sources s
             union select private.name_key(h.name) from public.host_entries h
             union select private.name_key(n) from public.teams t cross join unnest(t.school_name || t.aliases) n
                   where t.local) k (key)
       where k.key = v_key
          or (v_key like '% %' and string_to_array(v_key, ' ') <@ string_to_array(k.key, ' '))
          or (k.key like '% %' and string_to_array(k.key, ' ') <@ string_to_array(v_key, ' '))) then
    return null;
  end if;
  if r.kind = 'place' and (p_lat is null or p_lon is null) then raise exception 'ask_needs_pin'; end if;
  v_slug := left(regexp_replace(private.name_key(r.name), ' ', '-', 'g'), 60) || '-' || left(r.id::text, 4);
  select coalesce(jsonb_agg(l), '[]') into v_links from unnest(array[private.as_link('website', r.website),
    private.as_link('instagram', r.instagram), private.as_link('facebook', r.facebook)]) l where l is not null;
  if r.kind = 'place' then
    -- A street kept private: its page shows none, and its spot is rounded to about a kilometre (two decimals), so
    -- anyone who reads `places` finds the neighbourhood, never the front door (business-accounts 05 review).
    insert into public.places (entry_id, name, address, lat, lon, family, source, links, primary_type, types)
    values (v_slug, r.name, case when r.show_street then r.address end,
            case when r.show_street then p_lat else round(p_lat::numeric, 2)::double precision end,
            case when r.show_street then p_lon else round(p_lon::numeric, 2)::double precision end,
            'business', 'owner', v_links,
            r.category, case when r.category is null then '{}' else array[r.category] end);
    insert into public.place_facts (entry_id, town) values (v_slug, r.town);
    v_target := v_slug;
  else
    insert into public.town_pages (town, slug, name, kind, source_name, organizer, links)
    -- A source name no Event carries: an unproved page never hosts found Events, even ones that arrive under its name
    -- later. An agent sets the Events' own once the owner proves it.
    values (r.town, v_slug, r.name, 'Organizer', 'ask:' || r.id, true, v_links)
    returning id::text into v_target;
  end if;
  insert into public.place_claims (user_id, kind, target, state, proof, typed, decided_at)
  values (r.user_id, r.kind, v_target, 'linked', 'made', r.name, now());
  update public.place_proposals set state = 'linked', target = v_target, decided_at = now() where id = p_id;
  return v_target;
end;
$$;
