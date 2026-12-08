-- business-accounts 05 review: a home business's spot is rounded when its street is kept off its page.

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
begin
  select * into r from public.place_proposals where id = p_id and state = 'open' for update;
  if r.id is null then return null; end if;
  if private.same_name(r.town, r.name) is not null then
    update public.place_proposals set state = 'declined', note = 'already here', decided_at = now() where id = p_id;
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
    values (r.town, v_slug, r.name, 'Organizer', r.name, true, v_links)
    returning id::text into v_target;
  end if;
  insert into public.place_claims (user_id, kind, target, state, proof, typed, decided_at)
  values (r.user_id, r.kind, v_target, 'linked', 'made', r.name, now());
  update public.place_proposals set state = 'linked', target = v_target, decided_at = now() where id = p_id;
  return v_target;
end;
$$;
