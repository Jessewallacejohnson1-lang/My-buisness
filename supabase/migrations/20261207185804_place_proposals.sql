-- An owner adds their business or Organizer page when BlockParty doesn't have it (BP app docs/plans/business-accounts,
-- ticket 05). Jesse, 2026-12-07: "yes to all if they create there own no need for approval just ai review making sure
-- it doesnt have any violating info". The ask is kept here; the AI check (moderate-post, `ask`) reads it, and on two
-- yeses publish_ask makes the page and links the owner at once (proof 'made'). A name BlockParty already has makes no
-- page: propose_place refuses it and the app opens that page's own Claim. An ask the check can't settle (a split, no
-- answer, a business street with no map pin) stays open for an agent (source-registry, "An owner asked for a page").
--
--   propose_place(...)   the owner's ask: one open an account, 13 or older, no Claim waiting, not while running a page.
--   claim_ask(id, user)  the check's one pass at an ask (service role).
--   publish_ask(id, lat, lon)  two yeses: the page and the link (service role).
--   decide_proposal(...) an agent's answer for an ask left open, service role: 'linked' to a live page, or 'declined'.

create table public.place_proposals (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references auth.users on delete cascade,
  town        text not null,                              -- the app's Town.slug
  kind        text not null check (kind in ('place', 'page')),  -- page: an Organizer's (ticket 08)
  name        text not null,
  address     text,
  website     text,                                       -- as typed, like the two below
  instagram   text,
  facebook    text,
  state       text not null default 'open' check (state in ('open', 'linked', 'declined')),
  target      text,                                       -- the Place's entry id or the page's id, once linked
  note        text,                                       -- why it was declined
  checked_at  timestamptz,                                -- the AI check's one pass
  created_at  timestamptz not null default now(),
  decided_at  timestamptz
);

-- The cap: one open ask an account.
create unique index place_proposals_one_open on public.place_proposals (user_id) where state = 'open';

revoke all on public.place_proposals from anon, authenticated;
grant select on public.place_proposals to authenticated;
alter table public.place_proposals enable row level security;
create policy "own proposals, and Jesse reads all" on public.place_proposals for select to authenticated
  using (user_id = (select auth.uid()) or (select public.is_admin()));

-- A link the owner made by adding the page: 'made'.
alter table public.place_claims drop constraint place_claims_proof_check;
alter table public.place_claims add constraint place_claims_proof_check check (proof in ('email', 'jesse', 'made'));

-- The town's open Place or page with this name or other name, if any: its entry id or page id.
create or replace function private.same_name(p_town text, p_name text)
returns text
language sql
stable
set search_path = ''
as $$
  select coalesce(
    (select p.entry_id from public.places p join public.place_facts f on f.entry_id = p.entry_id
     where f.town = p_town and p.closed_at is null
       and (private.name_key(p.name) = private.name_key(p_name)
            or private.name_key(p_name) = any (select private.name_key(o) from unnest(f.other_names) o))
     limit 1),
    (select g.id::text from public.town_pages g
     where g.town = p_town and private.name_key(g.name) = private.name_key(p_name) limit 1))
$$;

create or replace function public.propose_place(p_town text, p_kind text, p_name text, p_address text default null,
                                                p_website text default null, p_instagram text default null,
                                                p_facebook text default null)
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
  insert into public.place_proposals (user_id, town, kind, name, address, website, instagram, facebook)
  values (auth.uid(), left(btrim(p_town), 40), p_kind, v_name, left(v_address, 120),
          left(nullif(btrim(p_website), ''), 200), left(nullif(btrim(p_instagram), ''), 200),
          left(nullif(btrim(p_facebook), ''), 200))
  returning id into v_id;
  return v_id;
end;
$$;

-- The AI check's one pass: the caller's own open ask, not checked before. No row otherwise.
create or replace function public.claim_ask(p_id uuid, p_user uuid)
returns setof public.place_proposals
language sql
volatile
security definer
set search_path = ''
as $$
  update public.place_proposals set checked_at = now()
  where id = p_id and user_id = p_user and state = 'open' and checked_at is null
  returning *
$$;

-- A web address as a link, https:// in front when it has none; an Instagram or Facebook handle ("@joetownrocks", no
-- dot) as its page there; null for nothing.
create or replace function private.as_link(p_kind text, p_url text)
returns jsonb
language sql
immutable
set search_path = ''
as $$
  select case when nullif(btrim(p_url), '') is null then null
    else jsonb_build_object('kind', p_kind, 'url', case
      when btrim(p_url) ~* '^https?://' then btrim(p_url)
      when p_kind in ('instagram', 'facebook') and btrim(p_url) !~ '\.' then
        'https://' || p_kind || '.com/' || ltrim(btrim(p_url), '@')
      else 'https://' || btrim(p_url) end) end
$$;

-- Two yeses: the page goes live and its owner runs it. A Place needs its map pin (p_lat, p_lon); an Organizer's page
-- has none. Returns the Place's entry id or the page's id; null when the ask is no longer open or the name was taken
-- meanwhile (then declined, 'already here').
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
    insert into public.places (entry_id, name, address, lat, lon, family, source, links)
    values (v_slug, r.name, r.address, p_lat, p_lon, 'business', 'owner', v_links);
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

-- An agent's answer for an ask the check left open. 'linked': its page is live as (p_kind, p_target); its owner gets a
-- waiting Claim on it, unless they hold another Claim, already run something, were turned down there, or someone runs
-- it: then it is declined with that note. 'declined': not a real place, or it broke the rules (p_note says why). An ask
-- no longer open is left as it is, so calling twice is safe. Returns the ask's state after.
create or replace function public.decide_proposal(p_id uuid, p_state text, p_kind text default null,
                                                  p_target text default null, p_note text default null)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  r public.place_proposals;
  v_why text;
begin
  select * into r from public.place_proposals where id = p_id for update;
  if r.id is null then raise exception 'proposal_none'; end if;
  if r.state <> 'open' then return r.state; end if;
  if p_state = 'declined' then
    update public.place_proposals set state = 'declined', note = p_note, decided_at = now() where id = p_id;
    return 'declined';
  end if;
  if p_state <> 'linked' or p_kind not in ('place', 'page') or p_target is null then
    raise exception 'proposal_bad_decision';
  end if;
  if p_kind = 'place' and not exists (select 1 from public.places p where p.entry_id = p_target and p.closed_at is null) then
    raise exception 'claim_no_place';
  end if;
  if p_kind = 'page' and not exists (select 1 from public.town_pages g where g.id::text = p_target and g.organizer) then
    raise exception 'claim_no_page';
  end if;
  v_why := case
    when exists (select 1 from public.place_claims c where c.kind = p_kind and c.target = p_target and c.state = 'linked')
      then 'someone runs it'
    when exists (select 1 from public.place_claims c where c.user_id = r.user_id and c.state = 'linked')
      then 'the owner runs another page'
    when exists (select 1 from public.place_claims c where c.user_id = r.user_id and c.kind = p_kind
                 and c.target = p_target and c.state in ('turned_down', 'removed'))
      then 'the owner was turned down there'
    when exists (select 1 from public.place_claims c where c.user_id = r.user_id and c.state = 'waiting')
      then 'the owner has another Claim waiting'
  end;
  if v_why is not null then
    update public.place_proposals set state = 'declined', target = p_target, note = v_why, decided_at = now()
    where id = p_id;
    return 'declined';
  end if;
  insert into public.place_claims (user_id, kind, target, typed) values (r.user_id, p_kind, p_target, r.name);
  update public.place_proposals set state = 'linked', target = p_target, decided_at = now() where id = p_id;
  return 'linked';
end;
$$;

revoke execute on function private.same_name(text, text), private.as_link(text, text) from public, anon, authenticated;
revoke execute on function public.propose_place(text, text, text, text, text, text, text),
  public.claim_ask(uuid, uuid), public.publish_ask(uuid, double precision, double precision),
  public.decide_proposal(uuid, text, text, text, text) from public, anon, authenticated;
grant execute on function public.propose_place(text, text, text, text, text, text, text) to authenticated;
grant execute on function public.claim_ask(uuid, uuid), public.publish_ask(uuid, double precision, double precision),
  public.decide_proposal(uuid, text, text, text, text) to service_role;
