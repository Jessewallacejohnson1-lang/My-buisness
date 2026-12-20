-- Nobody becomes a host's Organizer page by typing its name (BP app docs/plans/break-it, ticket 01; Jesse's yes to the
-- live change, Check-in 1). Before, Add your business > Organizer made a page under any name the AI check found
-- plausible and linked the asker at once (proof 'made'), and card_host put that page first as the host of every Event
-- found under that name: 'St. Joseph Lions Club' (15 upcoming Events) or 'SJU Athletics' (62) could be anyone's.
--
--   propose_place  refuses a Town Block Party doesn't have ('proposal_bad_town'): another word skipped the name check.
--   publish_ask    an ask under a name Events arrive by (club_events.source_name, sources.name, host_entries.name)
--                  or a local school's name makes no page: it stays open for an agent, who checks the asker's proof,
--                  makes the page and gives them a waiting Claim Jesse approves (Jesse's rule, business-accounts 05: an
--                  Organizer we already have becomes a Claim). An Organizer page it does make gets source name 'ask:<id>',
--                  so it hosts no found Event until an agent sets one after proof.
--
-- Copied from the live functions (20261219014249_request_answer_reaches_owner.sql,
-- 20261208045913_place_proposal_hidden_spot.sql) with only those lines added. Roll back: apply those two again.
-- Live on 2026-12-19: no Organizer page was made by an ask (no page Claims at all), so nothing to undo.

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
  v_open public.place_proposals;
  v_id uuid;
begin
  perform private.check_claimer();
  -- Only a Town Block Party has: another word skipped the name check and the one-page-a-source index (break-it 01).
  if not exists (select 1 from public.place_facts f where f.town = btrim(p_town)) then
    raise exception 'proposal_bad_town';
  end if;
  if p_kind not in ('place', 'page') then raise exception 'proposal_bad_kind'; end if;
  if v_name is null or length(v_name) < 2 or length(v_name) > 80 then raise exception 'proposal_bad_name'; end if;
  if p_kind = 'place' and v_address is null then raise exception 'proposal_needs_address'; end if;
  if exists (select 1 from public.place_claims c where c.user_id = auth.uid() and c.state = 'linked') then
    raise exception 'claim_one_place';
  end if;
  -- Locked, so the AI check's claim_ask can't read it halfway through this Send.
  select * into v_open from public.place_proposals p where p.user_id = auth.uid() and p.state = 'open' for update;
  if v_open.id is not null and v_open.checked_at is not null then
    raise exception 'proposal_open';
  end if;
  -- Each Send costs two AI readings: five a day, as a post's cap. Sending a never-read request again adds no row.
  if v_open.id is null and (select count(*) from public.place_proposals p
      where p.user_id = auth.uid() and p.created_at > now() - interval '1 day') >= 5 then
    raise exception 'proposal_limit';
  end if;
  if exists (select 1 from public.place_claims c where c.user_id = auth.uid() and c.state = 'waiting') then
    raise exception 'proposal_claim_waiting';
  end if;
  -- Already here: no second page; the app opens its Claim (Jesse's yes, 2026-12-07).
  if private.same_name(btrim(p_town), v_name) is not null then raise exception 'proposal_exists'; end if;
  if v_open.id is not null then
    update public.place_proposals
    set town = left(btrim(p_town), 40), kind = p_kind, name = v_name, address = left(v_address, 120),
        website = left(nullif(btrim(p_website), ''), 200), instagram = left(nullif(btrim(p_instagram), ''), 200),
        facebook = left(nullif(btrim(p_facebook), ''), 200),
        category = case when p_kind = 'place' and p_category ~ '^[a-z_]{2,60}$' then p_category end,
        show_street = p_kind <> 'place' or coalesce(p_show_street, true)
    where id = v_open.id;
    return v_open.id;
  end if;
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
  -- A host Block Party already finds Events by, or a local school: the asker proves it first, for a Place too (its page
  -- posts under that name). Left open for an agent, who makes the page and links it as a waiting Claim for Jesse
  -- (decide_proposal; source-registry, "An owner asked for a page"). The app says it's waiting.
  if private.name_key(r.name) in (
       select private.name_key(e.source_name) from public.club_events e
       union select private.name_key(s.name) from public.sources s
       union select private.name_key(h.name) from public.host_entries h
       union select private.name_key(n) from public.teams t cross join unnest(t.school_name || t.aliases) n
             where t.local) then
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
