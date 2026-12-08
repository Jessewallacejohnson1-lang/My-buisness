-- business-accounts 05, round 6 (Jesse's yes 2026-12-07): the ask keeps the owner's category (Search's key for a kind,
-- `places.primary_type`) and their "Show the street on its page" switch. Off, the Place goes live with no street.
alter table public.place_proposals add column category text,
  add column show_street boolean not null default true;

drop function public.propose_place(text, text, text, text, text, text, text);

create or replace function public.propose_place(p_town text, p_kind text, p_name text, p_address text default null,
                                                p_website text default null, p_instagram text default null,
                                                p_facebook text default null, p_category text default null,
                                                p_show_street boolean default true)
returns uuid
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_name text := nullif(btrim(p_name), '');
  v_address text := nullif(btrim(p_address), '');
  v_id uuid;
begin
  perform private.check_claimer();
  if p_kind not in ('place', 'page') then raise exception 'proposal_bad_kind'; end if;
  if v_name is null or length(v_name) < 2 or length(v_name) > 80 then raise exception 'proposal_bad_name'; end if;
  if p_kind = 'place' and v_address is null then raise exception 'proposal_needs_address'; end if;
  if exists (select 1 from public.place_claims c where c.user_id = auth.uid() and c.state = 'linked') then
    raise exception 'claim_one_place';
  end if;
  if exists (select 1 from public.place_proposals p where p.user_id = auth.uid() and p.state = 'open') then
    raise exception 'proposal_open';
  end if;
  -- Each Send costs two AI readings: five a day, as a post's cap.
  if (select count(*) from public.place_proposals p
      where p.user_id = auth.uid() and p.created_at > now() - interval '1 day') >= 5 then
    raise exception 'proposal_limit';
  end if;
  if exists (select 1 from public.place_claims c where c.user_id = auth.uid() and c.state = 'waiting') then
    raise exception 'proposal_claim_waiting';
  end if;
  -- Already here: no second page; the app opens its Claim (Jesse's yes, 2026-12-07).
  if private.same_name(btrim(p_town), v_name) is not null then raise exception 'proposal_exists'; end if;
  insert into public.place_proposals (user_id, town, kind, name, address, website, instagram, facebook, category,
                                      show_street)
  values (auth.uid(), left(btrim(p_town), 40), p_kind, v_name, left(v_address, 120),
          left(nullif(btrim(p_website), ''), 200), left(nullif(btrim(p_instagram), ''), 200),
          left(nullif(btrim(p_facebook), ''), 200),
          case when p_kind = 'place' and p_category ~ '^[a-z_]{2,60}$' then p_category end,
          p_kind <> 'place' or coalesce(p_show_street, true))
  returning id into v_id;
  return v_id;
end;
$$;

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
    -- A street kept private: its page shows none. The pin stays for the check's own use; the app draws no Place pins.
    insert into public.places (entry_id, name, address, lat, lon, family, source, links, primary_type, types)
    values (v_slug, r.name, case when r.show_street then r.address end, p_lat, p_lon, 'business', 'owner', v_links,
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

revoke execute on function public.propose_place(text, text, text, text, text, text, text, text, boolean)
  from public, anon, authenticated;
grant execute on function public.propose_place(text, text, text, text, text, text, text, text, boolean) to authenticated;
