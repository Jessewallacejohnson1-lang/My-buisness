-- The match and the link (BP app docs/plans/business-accounts, ticket 02; Jesse, 2026-11-13 and 2026-12-05): an owner's
-- account linked to the Place page Block Party already made, and only the server decides when. No screen yet.
--
--   match_places(town, name)   up to five open, unclaimed Places in that Town for the name typed, best first; a Place whose
--                              listed number is the caller's own checked number first, marked. Never a phone number.
--   claim_place(entry, typed)  a Claim, waiting. An account holds one waiting Claim; a new pick replaces it.
--   send_claim_code(local)     a six-digit code to local@<the Place's own website domain>, through Resend.
--   check_claim_code(code)     the right code links at once (the email rung of SPEC's Ladder); else it stays waiting.
--   decide_claim(id, state)    Jesse's admin account only: approve (linked), turn down, or remove a link.
--   unlink_place()             the owner lets go of their Place, or drops their waiting Claim. Delete account does the
--                              same: a Claim goes with its account.
--   runs_place(entry)          the one question every later owner feature asks: does this account run this Place?
--
-- Postcards are skipped for Launch (Jesse, 2026-12-05, Q22) and the Facebook rung waits for meta-link, so a Claim
-- without the email code waits for Jesse's Approve. A phone match never links: it is evidence for Review, and phone
-- sign-in is off (onboarding 56), so it can't fire at Launch.
-- Needs the Vault secret 'resend' (a Resend API key) before the first code can be sent.

create extension if not exists pg_trgm with schema extensions;

-- What the match reads about a Place that its page doesn't show: its Town, its listed phone number and its other
-- names, from the registry (sources/<town>-mn.md) by sources/scripts/place_rows.py. Server-side only: no app reads
-- it; Jesse's admin account does, for the number he calls in Review.
create table public.place_facts (
  entry_id    text primary key,               -- places.entry_id
  town        text not null,                  -- the registry's town, as the app's Town.slug ('st-joseph-mn')
  phone       text,                           -- as the registry writes it
  other_names text[] not null default '{}'    -- the registry's aka
);
alter table public.place_facts enable row level security;
revoke all on public.place_facts from anon, authenticated;
grant select on public.place_facts to authenticated;
create policy "Jesse reads place facts" on public.place_facts for select to authenticated using (public.is_admin());

-- A Claim: one account asking for one Place (or, from ticket 08, an Organizer's page), and where it stands.
create table public.place_claims (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references auth.users on delete cascade,
  kind        text not null default 'place' check (kind in ('place', 'page')),  -- page: town_pages, ticket 08
  target      text not null,                  -- places.entry_id, or the page's id
  state       text not null default 'waiting' check (state in ('waiting', 'linked', 'turned_down', 'removed')),
  proof       text check (proof in ('email', 'jesse')),  -- how a link was proven
  proof_email text,                           -- the address the code went to, once it linked
  typed       text,                           -- the name the owner typed, for Review
  phone_match boolean not null default false, -- their checked number is the Place's listed one: evidence, never a link
  created_at  timestamptz not null default now(),
  decided_at  timestamptz,
  check ((state = 'linked') = (proof is not null) or state = 'removed')
);
-- One owner per Place, one Place per owner and one waiting Claim per account, to start (SPEC). Chains and co-owners
-- drop the first two.
create unique index place_claims_one_owner on public.place_claims (kind, target) where state = 'linked';
create unique index place_claims_one_place on public.place_claims (user_id) where state = 'linked';
create unique index place_claims_one_waiting on public.place_claims (user_id) where state = 'waiting';
create index place_claims_target on public.place_claims (kind, target);
alter table public.place_claims enable row level security;
revoke all on public.place_claims from anon, authenticated;
grant select on public.place_claims to authenticated;
create policy "own claims, and Jesse reads all" on public.place_claims for select to authenticated
  using (user_id = (select auth.uid()) or (select public.is_admin()));

-- The code sent for a waiting Claim, never readable through the API (a six-digit code's hash is no secret).
create table private.claim_codes (
  claim_id   uuid primary key references public.place_claims on delete cascade,
  email      text not null,
  code_hash  text not null,
  expires_at timestamptz not null,
  tries      int not null default 0,
  sent       int not null default 1
);
revoke all on private.claim_codes from public, anon, authenticated;

-- A name as the match compares it: lower case, no apostrophes, & as "and", Saint as St, "the" dropped.
create or replace function private.name_key(p text)
returns text
language sql
immutable
set search_path = ''
as $$
  select btrim(regexp_replace(regexp_replace(regexp_replace(regexp_replace(regexp_replace(
    lower(coalesce(p, '')), '[''’`]', '', 'g'), '&', ' and ', 'g'), '\msaint\M', 'st', 'g'),
    '\mthe\M', ' ', 'g'), '[^a-z0-9]+', ' ', 'g'))
$$;

-- A phone number's last ten digits, the way two numbers are compared.
create or replace function private.phone_key(p text)
returns text
language sql
immutable
set search_path = ''
as $$
  select nullif(right(regexp_replace(coalesce(p, ''), '\D', '', 'g'), 10), '')
$$;

-- The Place's own website domain, when an email there can prove the Place: its website is the home of a site (a page
-- inside someone else's site is a chain's or a host's), the site isn't a shared host, and no other open Place lists
-- it. Else null.
create or replace function private.own_domain(p_entry text)
returns text
language sql
stable
set search_path = ''
as $$
  with site as (
    select p.entry_id,
           regexp_replace(lower(substring(l ->> 'url' from '^https?://([^/?#:]+)')), '^www\.', '') as host,
           coalesce(nullif(substring(l ->> 'url' from '^https?://[^/?#]+(/[^?#]*)'), ''), '/') as path
    from public.places p
    cross join lateral jsonb_array_elements(coalesce(p.links, '[]')) l
    where p.closed_at is null and l ->> 'kind' = 'website'
  )
  select s.host
  from site s
  where s.entry_id = p_entry and s.path = '/' and s.host like '%.%'
    and not exists (select 1 from unnest(array['facebook.com', 'instagram.com', 'linktr.ee', 'wixsite.com',
          'squarespace.com', 'square.site', 'godaddysites.com', 'weebly.com', 'wordpress.com', 'blogspot.com',
          'business.site', 'google.com', 'vagaro.com', 'massagetherapy.com', 'clientsecure.me', 'restaurant888.com',
          'gmail.com', 'yahoo.com', 'outlook.com', 'hotmail.com', 'aol.com', 'icloud.com']) d
                    where s.host = d or s.host like '%.' || d)
    and (select count(distinct o.entry_id) from site o where o.host = s.host) = 1
  limit 1
$$;

-- The caller's own phone number, once a text code checked it.
create or replace function private.my_phone()
returns text
language sql
stable
security definer
set search_path = ''
as $$
  select private.phone_key(u.phone) from auth.users u
  where u.id = auth.uid() and u.phone_confirmed_at is not null
$$;

create or replace function public.match_places(p_town text, p_name text)
returns table (entry_id text, name text, address text, logo_url text, email_domain text, phone_match boolean)
language sql
stable
security definer
set search_path = ''
as $$
  with typed as (
    select private.name_key(p_name) as t, private.my_phone() as phone
  ), scored as (
    select p.entry_id, p.name, p.address, p.logo_url,
           coalesce(typed.phone = private.phone_key(f.phone), false) as phone_match,
           (select max(extensions.word_similarity(typed.t, k) + extensions.similarity(typed.t, k))
            from unnest(p.name || f.other_names) n, private.name_key(n) k
            where typed.t <> '') as score
    from typed, public.places p
    join public.place_facts f on f.entry_id = p.entry_id
    where f.town = p_town and p.closed_at is null
      and not exists (select 1 from public.place_claims c
                      where c.kind = 'place' and c.target = p.entry_id and c.state = 'linked')
  )
  select s.entry_id, s.name, s.address, s.logo_url, private.own_domain(s.entry_id), s.phone_match
  from scored s
  where s.phone_match or s.score >= 0.6
  order by s.phone_match desc, s.score desc nulls last, s.name
  limit 5
$$;

-- Links a waiting Claim: anyone else waiting on that Place is turned down.
create or replace function private.link_claim(p_claim uuid, p_proof text, p_email text)
returns void
language plpgsql
set search_path = ''
as $$
declare
  c public.place_claims;
begin
  update public.place_claims set state = 'linked', proof = p_proof, proof_email = p_email, decided_at = now()
  where id = p_claim and state = 'waiting'
  returning * into c;
  if c.id is null then raise exception 'claim_not_waiting'; end if;
  update public.place_claims set state = 'turned_down', decided_at = now()
  where kind = c.kind and target = c.target and state = 'waiting' and id <> c.id;
  delete from private.claim_codes where claim_id = c.id;
end;
$$;

create or replace function public.claim_place(p_entry text, p_typed text default null)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  v_phone text;
begin
  if me is null or not public.is_real_account() then
    raise exception 'claim_needs_account' using errcode = '42501';
  end if;
  -- An Owner is 18 or older (Jesse, 2026-11-20), by the birthday given at sign-up.
  if not exists (select 1 from public.town_profiles t
                 where t.user_id = me and t.birthday <= current_date - interval '18 years') then
    raise exception 'claim_owner_age';
  end if;
  select f.phone into v_phone
  from public.places p join public.place_facts f on f.entry_id = p.entry_id
  where p.entry_id = p_entry and p.closed_at is null;
  if not found then raise exception 'claim_no_place'; end if;
  if exists (select 1 from public.place_claims c where c.user_id = me and c.kind = 'place' and c.target = p_entry
             and c.state in ('turned_down', 'removed')) then
    raise exception 'claim_turned_down';
  end if;
  if exists (select 1 from public.place_claims c where c.kind = 'place' and c.target = p_entry and c.state = 'linked') then
    raise exception 'claim_taken';
  end if;
  if exists (select 1 from public.place_claims c where c.user_id = me and c.state = 'linked') then
    raise exception 'claim_one_place';
  end if;
  update public.place_claims set typed = coalesce(p_typed, typed)
  where user_id = me and state = 'waiting' and kind = 'place' and target = p_entry;
  if found then return 'waiting'; end if;
  delete from public.place_claims where user_id = me and state = 'waiting';
  insert into public.place_claims (user_id, kind, target, typed, phone_match)
  values (me, 'place', p_entry, p_typed, coalesce(private.my_phone() = private.phone_key(v_phone), false));
  return 'waiting';
end;
$$;

-- The code's email, through Resend (the sender Block Party's other email already uses), from the Vault secret 'resend'.
create or replace function private.send_code_email(p_to text, p_code text, p_place text)
returns void
language plpgsql
set search_path = ''
as $$
declare
  v_key text;
  v_status int;
  v_body text;
begin
  select s.decrypted_secret into v_key from vault.decrypted_secrets s where s.name = 'resend';
  if v_key is null then raise exception 'claim email: no resend key in Vault'; end if;
  perform extensions.http_set_curlopt('CURLOPT_TIMEOUT', '10');
  select r.status, r.content into v_status, v_body
  from extensions.http(('POST', 'https://api.resend.com/emails',
    array[extensions.http_header('Authorization', 'Bearer ' || v_key)],
    'application/json',
    jsonb_build_object(
      'from', 'Block Party <noreply@blockpartystjoe.com>',
      'to', jsonb_build_array(p_to),
      'subject', p_code || ' is your Block Party code',
      'text', format(E'%s is your code to show you run %s on Block Party. It works for 15 minutes.\n\n'
                     'Didn''t ask for it? You can ignore this email.', p_code, p_place))::text
    )::extensions.http_request) r;
  if v_status is null or v_status not between 200 and 299 then
    raise exception 'claim_email_failed: % %', v_status, left(v_body, 300);
  end if;
end;
$$;

-- Returns the address the code went to. Five codes a Claim; each works 15 minutes and for five tries.
create or replace function public.send_claim_code(p_local text)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  c public.place_claims;
  v_domain text;
  v_email text;
  v_code text;
begin
  select * into c from public.place_claims where user_id = auth.uid() and state = 'waiting' for update;
  if c.id is null then raise exception 'claim_none_waiting'; end if;
  v_domain := private.own_domain(c.target);
  if v_domain is null then raise exception 'claim_shared_domain'; end if;
  if coalesce(p_local, '') !~ '^[A-Za-z0-9._%+-]{1,64}$' then raise exception 'claim_bad_email'; end if;
  if (select k.sent from private.claim_codes k where k.claim_id = c.id) >= 5 then raise exception 'claim_code_limit'; end if;
  v_email := lower(p_local) || '@' || v_domain;
  -- Six digits from gen_random_uuid's random bits (the server's strong random).
  v_code := lpad(((('x' || left(replace(gen_random_uuid()::text, '-', ''), 8))::bit(32)::bigint) % 1000000)::text, 6, '0');
  insert into private.claim_codes as k (claim_id, email, code_hash, expires_at)
  values (c.id, v_email, encode(sha256(convert_to(c.id::text || v_code, 'UTF8')), 'hex'), now() + interval '15 minutes')
  on conflict (claim_id) do update
    set email = excluded.email, code_hash = excluded.code_hash, expires_at = excluded.expires_at, tries = 0,
        sent = k.sent + 1;
  perform private.send_code_email(v_email, v_code, (select p.name from public.places p where p.entry_id = c.target));
  return v_email;
end;
$$;

-- 'linked' for the right code; 'wrong' for another (the Claim still waits).
create or replace function public.check_claim_code(p_code text)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  c public.place_claims;
  k private.claim_codes;
begin
  select * into c from public.place_claims where user_id = auth.uid() and state = 'waiting' for update;
  if c.id is null then raise exception 'claim_none_waiting'; end if;
  select * into k from private.claim_codes where claim_id = c.id;
  if k.claim_id is null then raise exception 'claim_no_code'; end if;
  if k.expires_at < now() or k.tries >= 5 then raise exception 'claim_code_expired'; end if;
  if k.code_hash = encode(sha256(convert_to(c.id::text || coalesce(btrim(p_code), ''), 'UTF8')), 'hex') then
    perform private.link_claim(c.id, 'email', k.email);
    return 'linked';
  end if;
  update private.claim_codes set tries = tries + 1 where claim_id = c.id;
  return 'wrong';
end;
$$;

-- Jesse's admin account: 'linked' approves a waiting Claim, 'turned_down' closes it (that account can't claim the
-- Place again), 'removed' takes a link away (nor can that one).
create or replace function public.decide_claim(p_claim uuid, p_state text)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then raise exception 'claim_admin_only' using errcode = '42501'; end if;
  if p_state = 'linked' then
    perform private.link_claim(p_claim, 'jesse', null);
  elsif p_state = 'turned_down' then
    update public.place_claims set state = 'turned_down', decided_at = now() where id = p_claim and state = 'waiting';
    if not found then raise exception 'claim_not_waiting'; end if;
  elsif p_state = 'removed' then
    update public.place_claims set state = 'removed', decided_at = now() where id = p_claim and state = 'linked';
    if not found then raise exception 'claim_not_linked'; end if;
  else
    raise exception 'claim_bad_decision';
  end if;
end;
$$;

create or replace function public.unlink_place()
returns void
language sql
volatile
security definer
set search_path = ''
as $$
  delete from public.place_claims where user_id = auth.uid() and state in ('waiting', 'linked')
$$;

create or replace function public.runs_place(p_entry text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.place_claims c
                 where c.user_id = auth.uid() and c.kind = 'place' and c.target = p_entry and c.state = 'linked')
$$;

revoke execute on function private.name_key(text), private.phone_key(text), private.own_domain(text), private.my_phone(),
  private.link_claim(uuid, text, text), private.send_code_email(text, text, text) from public, anon, authenticated;
revoke execute on function public.match_places(text, text), public.claim_place(text, text), public.send_claim_code(text),
  public.check_claim_code(text), public.decide_claim(uuid, text), public.unlink_place(), public.runs_place(text)
  from public, anon;
grant execute on function public.match_places(text, text), public.claim_place(text, text), public.send_claim_code(text),
  public.check_claim_code(text), public.decide_claim(uuid, text), public.unlink_place(), public.runs_place(text)
  to authenticated;

-- Every Place row's facts as the registry held them on 2026-12-06 (place_rows.facts_of); place_rows.py --apply keeps
-- them current. A Place with no row here can't be matched.
insert into public.place_facts (entry_id, town, phone, other_names) values
  ('24-north-lofts-on-college-avenue', 'st-joseph-mn', '+13202573992', '{}'),
  ('2nd-avenue-cuts', 'st-joseph-mn', '3207611089', array['Danzl''s Barber Shop']),
  ('328-american-legion-post', 'st-joseph-mn', null, array['St. Joseph American Legion', 'John Kuebelbeck American Legion Post 328']),
  ('7-hills-staurolites', 'st-joseph-mn', '+17632600737', '{}'),
  ('academy-little-saints', 'st-joseph-mn', null, '{}'),
  ('accounting-ams-solutions-tax', 'st-joseph-mn', null, array['AMS Tax & Accounting Solutions, PA']),
  ('ace-hardware-lees', 'st-joseph-mn', null, '{}'),
  ('adam-mcarthur-agency', 'st-joseph-mn', '+13202519144', array['Adam McArthur Agency LLC American Family Insurance']),
  ('adara-home-health', 'st-joseph-mn', '+13202551882', '{}'),
  ('agency-insurance-omann', 'st-joseph-mn', null, '{}'),
  ('all-occasion-floral-gifts', 'st-joseph-mn', '3202532298', array['All Occasion Floral and Gifts featuring DJ''s Flower Bar & Tea', 'All Occasion Floral & Gifts']),
  ('amcon-block-precast', 'st-joseph-mn', '+13203630905', '{}'),
  ('american-bar-burger', 'st-joseph-mn', null, '{}'),
  ('american-manufacturing-group', 'st-joseph-mn', '13203637273', array['American Manufacturing Inc']),
  ('ami-auction', 'st-joseph-mn', '13203634650', '{}'),
  ('amy-farm-hedtke-state', 'st-joseph-mn', null, '{}'),
  ('anfinson-thompson-pa', 'st-joseph-mn', '13204412989', '{}'),
  ('angela-larcom-counseling', 'st-joseph-mn', '+13202603471', '{}'),
  ('angels-touch-massage', 'st-joseph-mn', '+13203637460', '{}'),
  ('anne-renee-bridal', 'st-joseph-mn', '+13205570034', '{}'),
  ('arlington-place-of-st-joseph', 'st-joseph-mn', '+13203631313', array['Arlington Place Assisted Living']),
  ('artisan-renovation-design', 'st-joseph-mn', '+13202491005', '{}'),
  ('arts-benedicta-center', 'st-joseph-mn', null, '{}'),
  ('arts-floral', 'st-joseph-mn', null, '{}'),
  ('association-electric-stearns', 'st-joseph-mn', null, '{}'),
  ('astech', 'st-joseph-mn', '3203638500', array['Asphalt Surface Technologies Corp']),
  ('audio-video-extremes', 'st-joseph-mn', '+13202175877', '{}'),
  ('auto-body-2000', 'st-joseph-mn', '+13203631116', array['Autobody 2000 Inc']),
  ('auto-oreilly-parts', 'st-joseph-mn', null, '{}'),
  ('avon-ag-lime', 'st-joseph-mn', '(320) 363-7915', '{}'),
  ('bad-habit-brewing', 'st-joseph-mn', null, '{}'),
  ('bank-kensington', 'st-joseph-mn', null, '{}'),
  ('bar-grill-sals', 'st-joseph-mn', null, array['Sal''s Bar & Grill']),
  ('barn', 'st-joseph-mn', null, '{}'),
  ('bdh-service-performance', 'st-joseph-mn', '+13204920545', '{}'),
  ('bed-breakfast-estates', 'st-joseph-mn', null, '{}'),
  ('bee-line-auto-sport', 'st-joseph-mn', '+13203631270', array['Bee Line Service Center', 'Bee Line Yamaha Super Store']),
  ('benedict-of-of-order-sisters-st', 'st-joseph-mn', null, array['Saint Benedict''s Monastery']),
  ('best-way-fabricating', 'st-joseph-mn', '3203634600', '{}'),
  ('beumer-outdoors', 'st-joseph-mn', '(320) 356-2252', '{}'),
  ('birchwood-electric-security-home-technol', 'st-joseph-mn', '(320) 363-8228', '{}'),
  ('birdies-pizza-garden-bar', 'st-joseph-mn', '+13202823492', '{}'),
  ('bl-grafx', 'st-joseph-mn', '+13202004893', array['B L GrafX LLC']),
  ('bliss-direct-media', 'st-joseph-mn', '13202711600', '{}'),
  ('bloom-styling-events', 'st-joseph-mn', '+13202916307', array[' Bloom Styling & Events']),
  ('blooming-buds-dispensary', 'st-joseph-mn', '+13202145100', '{}'),
  ('blush-salon', 'st-joseph-mn', '+13202678958', '{}'),
  ('bo-diddleys', 'st-joseph-mn', null, '{}'),
  ('boulder-ridge-apartments', 'st-joseph-mn', '+13203634900', '{}'),
  ('boutique-peony-white', 'st-joseph-mn', null, array['White Peony']),
  ('brenny-transportation', 'st-joseph-mn', null, '{}'),
  ('breth-zenzen-fire-protection', 'st-joseph-mn', '13203630900', '{}'),
  ('bruno-press', 'st-joseph-mn', null, '{}'),
  ('brush-roll-painting-deck-refinishing', 'st-joseph-mn', '3204202625', '{}'),
  ('bus-service-trobecs', 'st-joseph-mn', null, '{}'),
  ('c-l-excavating', 'st-joseph-mn', '13203631221', '{}'),
  ('capital-storage-rental-of-st-joseph', 'st-joseph-mn', '+13202533488', array['Ridgewood Storage']),
  ('caribou-coffee', 'st-joseph-mn', '+13203630011', '{}'),
  ('carlson-crossing-townhomes', 'st-joseph-mn', '+13205570195', array['Cloverdale Townhouses']),
  ('cedar-street-salon-spa', 'st-joseph-mn', '+13203630200', array['Aveda', 'Cedar Street Salon & Spa']),
  ('ceiling-floor-to', 'st-joseph-mn', null, '{}'),
  ('centennial-park', 'st-joseph-mn', null, '{}'),
  ('center-garden-thomsens', 'st-joseph-mn', null, '{}'),
  ('centracare-clinic-st-joseph', 'st-joseph-mn', '3203637765', array['Centracare Clinic', 'Christopher Thompson, MD', 'Dr. Thomas J. Newton, MD', 'Katrina Wherry, MD', 'Newton Thomas MD', 'Sean Wherry, MD', 'St. Joe Clinic', 'CentraCare - St. Joseph Clinic']),
  ('central-canvas-manufacturing', 'st-joseph-mn', '+13203631065', array['Central Canvas Mfg Inc', 'Central Canvas Mfg. Inc']),
  ('central-minnesota-detailing', 'st-joseph-mn', '+13208030849', '{}'),
  ('central-minnesota-prefinish', 'st-joseph-mn', '+13203634301', '{}'),
  ('central-mn-realty', 'st-joseph-mn', null, '{}'),
  ('chem-dry-of-st-cloud', 'st-joseph-mn', '3202529799', '{}'),
  ('china-one', 'st-joseph-mn', null, '{}'),
  ('chiropractic-connection-pc', 'st-joseph-mn', '+13203634694', array['Chiropractic Connection']),
  ('church-jospehs-st', 'st-joseph-mn', '+13203637505', array['St. Joseph Catholic Church', 'Saint Joseph Catholic Church', 'St. Joseph Parish']),
  ('church-life-of-river', 'st-joseph-mn', null, '{}'),
  ('city-of-st-joseph-dog-park', 'st-joseph-mn', null, '{}'),
  ('clemens-library', 'st-joseph-mn', null, array['Clemens and Alcuin Libraries', 'Clemens and Alcuin Library', 'CSB SJU Libraries']),
  ('clinic-joseph-st-vet', 'st-joseph-mn', null, array['St. Joseph Veterinary Clinic']),
  ('cloverdale-park', 'st-joseph-mn', null, '{}'),
  ('cms-autobody', 'st-joseph-mn', '+13203637575', array['CMS Auto Body']),
  ('coborns', 'st-joseph-mn', null, array['Coborn''s Grocery Store', 'Coborn''s Pharmacy']),
  ('cole-papers', 'st-joseph-mn', '(320) 251-5312', '{}'),
  ('collegeville-brokerage', 'st-joseph-mn', '+13203637656', array['Collegeville Development Group', 'Jon Petters Collegeville Brokerage']),
  ('collegeville-communities', 'st-joseph-mn', null, '{}'),
  ('collegeville-orchards', 'st-joseph-mn', '+13203567609', '{}'),
  ('complete-coverage-rental', 'st-joseph-mn', '3204120623', '{}'),
  ('computer-repair-unlimited', 'st-joseph-mn', '+13203098645', '{}'),
  ('consumer-directions', 'st-joseph-mn', null, '{}'),
  ('cost-cutters', 'st-joseph-mn', '3202714247', '{}'),
  ('country-manor-of-woodcrest', 'st-joseph-mn', null, '{}'),
  ('cow-wandering', 'st-joseph-mn', null, '{}'),
  ('crafted-skin-clinic', 'st-joseph-mn', '+13204798500', '{}'),
  ('creamery-lofts', 'st-joseph-mn', null, '{}'),
  ('creations-in-candles', 'st-joseph-mn', '+13203637557', '{}'),
  ('csb', 'st-joseph-mn', null, array['CSB']),
  ('curtis-marketing-group', 'st-joseph-mn', '(320) 363-0210', '{}'),
  ('cutters-lawn-service', 'st-joseph-mn', '(320) 333-8387', '{}'),
  ('daisy-day', 'st-joseph-mn', null, '{}'),
  ('dancing-bears-b-b', 'st-joseph-mn', '(320) 363-7723', '{}'),
  ('daniel-funeral-home', 'st-joseph-mn', '+13203637783', '{}'),
  ('darling-dog-care', 'st-joseph-mn', '+13204910522', '{}'),
  ('department-joseph-police-st', 'st-joseph-mn', null, '{}'),
  ('deters-accounting-tax-service', 'st-joseph-mn', '+13204054741', '{}'),
  ('diamond-energy-systems', 'st-joseph-mn', '(320) 363-8338', '{}'),
  ('distillery-obbink', 'st-joseph-mn', null, array['Obbink Distillery']),
  ('djs-flower-bar-tea', 'st-joseph-mn', '+13203637920', '{}'),
  ('dkt-auto-diesel-repair', 'st-joseph-mn', '+17632503039', '{}'),
  ('dollar-general', 'st-joseph-mn', null, '{}'),
  ('dovetail-design-remodeling', 'st-joseph-mn', '+13205570043', '{}'),
  ('dsl-st-joseph', 'st-joseph-mn', '2183034404', '{}'),
  ('edward-jones', 'st-joseph-mn', null, '{}'),
  ('ehlinger-lawn-service', 'st-joseph-mn', '+13202509337', '{}'),
  ('elite-refrigeration-heating-air-conditio', 'st-joseph-mn', '+13204060864', '{}'),
  ('emerald-companies', 'st-joseph-mn', '13202515296', array['Emerald Lawn Care']),
  ('emptypagestudios', 'st-joseph-mn', '+13204202105', '{}'),
  ('episcopal-house-of-prayer', 'st-joseph-mn', null, '{}'),
  ('executive-express', 'st-joseph-mn', '+13202532226', '{}'),
  ('exponential-chiropractic-healing-center', 'st-joseph-mn', '+13203634573', array['Brian Koltes', 'Jerry Wetterling DC', 'St. Joseph Family Chiropractic']),
  ('fabral', 'st-joseph-mn', '+19295217326', '{}'),
  ('fieldstone-farm', 'st-joseph-mn', '+13203630135', '{}'),
  ('fifth-gear-repair', 'st-joseph-mn', '(320) 363-7250', '{}'),
  ('financial-magnifi', 'st-joseph-mn', null, '{}'),
  ('fine-line-entertainment', 'st-joseph-mn', '+13204286064', '{}'),
  ('finken-companies', 'st-joseph-mn', '+17634935288', '{}'),
  ('five-star-transport-solutions', 'st-joseph-mn', '3204334391', '{}'),
  ('flaten-taxidermy', 'st-joseph-mn', '+13202600441', '{}'),
  ('flour-and-flower', 'st-joseph-mn', null, array['Flour & Flower']),
  ('food-house-tap', 'st-joseph-mn', null, array['The House Food and Tap']),
  ('forest-mushrooms', 'st-joseph-mn', '+13203637956', '{}'),
  ('full-circle-water', 'st-joseph-mn', '3205294035', array['Avista', 'Pristine Environmental']),
  ('garys-pizza', 'st-joseph-mn', null, '{}'),
  ('geris-country-kennels', 'st-joseph-mn', '+13202400458', '{}'),
  ('gm-drilling', 'st-joseph-mn', '3203637453', array['G M Drilling']),
  ('gold-country-trucking', 'st-joseph-mn', '13202710161', '{}'),
  ('golden-hill-doodles', 'st-joseph-mn', '3202605717', '{}'),
  ('golden-hour-tanning', 'st-joseph-mn', null, array['Golden Hour Wellness']),
  ('golden-rule-real-estate', 'st-joseph-mn', null, array['Dan DeMark Realtor']),
  ('grandview-buildings', 'st-joseph-mn', '3203634435', '{}'),
  ('granite-city-gymnastics', 'st-joseph-mn', '+13202513547', '{}'),
  ('granite-city-motor-car', 'st-joseph-mn', '+13202819007', '{}'),
  ('granite-city-window-cleaning', 'st-joseph-mn', '3202176319', '{}'),
  ('granite-services', 'st-joseph-mn', '13203634640', '{}'),
  ('greater-minnesota-mentoring-academy', 'st-joseph-mn', '+10123456789', '{}'),
  ('grey-face-rescue-retirement', 'st-joseph-mn', '+13202246156', '{}'),
  ('groundsman', 'st-joseph-mn', null, '{}'),
  ('gutter-shutter-of-st-cloud', 'st-joseph-mn', '3205601100', '{}'),
  ('hair-by-hanna', 'st-joseph-mn', '+13204291838', '{}'),
  ('hair-salon-styles-uptown', 'st-joseph-mn', null, array['Uptown Styles']),
  ('hansen-woodworks', 'st-joseph-mn', null, '{}'),
  ('hdc-development', 'st-joseph-mn', '13203634733', '{}'),
  ('health-joseph-st-wellness', 'st-joseph-mn', null, '{}'),
  ('heartland-door-sales', 'st-joseph-mn', '3203637423', '{}'),
  ('heim-kins-rescued-treasures', 'st-joseph-mn', '+13202481944', '{}'),
  ('heirborn-kennels', 'st-joseph-mn', '+13207615856', '{}'),
  ('hemker-park-zoo', 'st-joseph-mn', null, '{}'),
  ('her-hair-studio', 'st-joseph-mn', '+13204433899', '{}'),
  ('heymans-design', 'st-joseph-mn', '(320) 363-0132', array['Steve Heyman''s Word & Design']),
  ('hi-tec-electric', 'st-joseph-mn', '13203638808', '{}'),
  ('holistic-flower-farm', 'st-joseph-mn', null, '{}'),
  ('hollow-park', 'st-joseph-mn', null, '{}'),
  ('home-r-w', 'st-joseph-mn', null, array['W|R Home Co.', 'WR Home']),
  ('hometown-title', 'st-joseph-mn', null, '{}'),
  ('hudson', 'st-joseph-mn', null, '{}'),
  ('huls-bros-trucking', 'st-joseph-mn', '+13203637915', '{}'),
  ('illuminet', 'st-joseph-mn', '+13203330865', '{}'),
  ('impressions-hair-studio', 'st-joseph-mn', '+13202529960', '{}'),
  ('insurance-advisors-st-joseph', 'st-joseph-mn', '3203630007', array['KIA Insurance Inc', 'Insurance Advisors']),
  ('insurance-pierce', 'st-joseph-mn', null, '{}'),
  ('interstate-bearing-systems', 'st-joseph-mn', '+13202550804', '{}'),
  ('j-g-auto-detail', 'st-joseph-mn', '+16128761281', '{}'),
  ('jet-black', 'st-joseph-mn', '(320) 529-0697', '{}'),
  ('jk-monuments', 'st-joseph-mn', '3203872350', '{}'),
  ('joes-joseph-st', 'st-joseph-mn', null, '{}'),
  ('joetown-apartments', 'st-joseph-mn', '+13202586000', '{}'),
  ('joetown-smashburger', 'st-joseph-mn', null, array['Joetown Smashburger']),
  ('john-mondloch-remodeling', 'st-joseph-mn', '3202591244', '{}'),
  ('johns-taco', 'st-joseph-mn', null, '{}'),
  ('joseph-liquor-off-sale-st', 'st-joseph-mn', null, array['St. Joseph Offsale Liquor']),
  ('joseph-market-meat-st', 'st-joseph-mn', null, array['St. Joe Meat Market']),
  ('joseph-newsleaders-of-sartell-st-st-step', 'st-joseph-mn', null, array['The Newsleaders']),
  ('joseph-office-post-st', 'st-joseph-mn', null, array['United States Postal Service']),
  ('jrs-mobil-radiator-repair', 'st-joseph-mn', '(320) 363-7500', array['J R''s Auto Repair']),
  ('jupiter-moon', 'st-joseph-mn', null, '{}'),
  ('justina-massage', 'st-joseph-mn', null, array['Justina Massage']),
  ('k-autobody', 'st-joseph-mn', '+13202376004', '{}'),
  ('k-l-lawncare', 'st-joseph-mn', '3202488839', '{}'),
  ('k-welz-counseling-coaching', 'st-joseph-mn', '+13202161654', '{}'),
  ('kays-kitchen', 'st-joseph-mn', null, '{}'),
  ('kd-performance-horses', 'st-joseph-mn', '+13202606519', '{}'),
  ('keltic-konstruction', 'st-joseph-mn', '(320) 492-6609', '{}'),
  ('kennedy-community-school', 'st-joseph-mn', null, array['Kennedy Elementary']),
  ('kidstop', 'st-joseph-mn', '(320) 363-4737', array['Kids Stop']),
  ('king-of-hearths', 'st-joseph-mn', '+13203634671', '{}'),
  ('kings-kennels', 'st-joseph-mn', '+13202490465', '{}'),
  ('klein-builders', 'st-joseph-mn', '+13203567233', '{}'),
  ('klinefelter-park', 'st-joseph-mn', null, '{}'),
  ('kostreba-appliance-services-center', 'st-joseph-mn', '17633906267', array['Kostreba Appliance Services Center']),
  ('kpower-yoga', 'st-joseph-mn', null, '{}'),
  ('kraemer-lake-wildwood-county-park', 'st-joseph-mn', null, array['Kraemer Lake & Wildwood Park', 'Wildwood Park Maple Sugar Shack', 'Wildwood park picnic shelter and fishing pier']),
  ('krewe', 'st-joseph-mn', null, array['Krewe Restaurant']),
  ('kwik-trip', 'st-joseph-mn', null, '{}'),
  ('la-playette', 'st-joseph-mn', null, array['The La', 'La Playette Bar']),
  ('lane-marie-hair', 'st-joseph-mn', null, '{}'),
  ('leaps-bounds-childcare-preschool', 'st-joseph-mn', '3202674202', array['Leaps and Bounds Childcare']),
  ('lillian-leonard-primary', 'st-joseph-mn', '+13202917099', '{}'),
  ('little-shop-welding-repair', 'st-joseph-mn', '(320) 363-0485', array['Little Shop Welding, LLC']),
  ('local-blend', 'st-joseph-mn', null, '{}'),
  ('lookin-good-tint', 'st-joseph-mn', '+13203637690', array['Lookin Good']),
  ('mainstay', 'st-joseph-mn', '+13203586000', '{}'),
  ('malibu-tan', 'st-joseph-mn', '(320) 363-8485', array['Movies Etc & Tanning']),
  ('market-minnesota-street', 'st-joseph-mn', null, '{}'),
  ('marks-wallcoating', 'st-joseph-mn', '+13203634714', '{}'),
  ('mary-meadow-sunny', 'st-joseph-mn', null, '{}'),
  ('master-engraving-shoppe', 'st-joseph-mn', '+17633335410', '{}'),
  ('mcdonalds', 'st-joseph-mn', null, '{}'),
  ('memorial-park', 'st-joseph-mn', null, '{}'),
  ('metro-plumbing-heating', 'st-joseph-mn', '13203637761', '{}'),
  ('meyer-farm-project', 'st-joseph-mn', '+13208280019', '{}'),
  ('mid-state-tire-tiremaxx-wholesale', 'st-joseph-mn', null, array['TireMaxx Service Centers']),
  ('middy', 'st-joseph-mn', null, '{}'),
  ('mikes-electric', 'st-joseph-mn', '3203333110', '{}'),
  ('milbert-johnson-cotton-family-dentistry', 'st-joseph-mn', '+13203637729', array['Dr. Curt Cotton', 'Milbert Kelsey K DDS', 'Styles & Cotton Dental Office', 'Styles Dr, Cotton Dr & Milbert Dr...', 'Milbert Johnson Family Dentistry']),
  ('milk-and-honey-ciders', 'st-joseph-mn', null, '{}'),
  ('mill-stream-village', 'st-joseph-mn', '+13203637656', '{}'),
  ('millan-brothers-construction', 'st-joseph-mn', '+13209053499', '{}'),
  ('millstream-communications', 'st-joseph-mn', '+13203634562', array['Verizon Wireless Zone']),
  ('millstream-park', 'st-joseph-mn', null, '{}'),
  ('minnesota-association-of-farm-mutual-ins', 'st-joseph-mn', '+13202710909', array['Minnesota Assn of Farm Mutual', 'Minnesota Association of Farm Mutual']),
  ('minnesota-home-improvements', 'st-joseph-mn', '3204348804', array['Minnesota Home Improvement']),
  ('mission-nutrition', 'st-joseph-mn', '+13205570190', '{}'),
  ('mn-heavy-towing', 'st-joseph-mn', '3204295634', array['24 HOUR SEMI TRUCK TOWING', 'MN HEAVY TRUCK REPAIR']),
  ('monument-park', 'st-joseph-mn', null, '{}'),
  ('mortgages-on-main', 'st-joseph-mn', '(320) 271-4666', '{}'),
  ('municipal-athletic-complex', 'st-joseph-mn', null, '{}'),
  ('nami-solutions', 'st-joseph-mn', '3202305297', '{}'),
  ('neighbors-route-75', 'st-joseph-mn', '+13205570268', array['Neighbors Route 75 Bar and Grill', 'Stonehouse Tavern & Eatery', 'Neighbors Bar & Grill']),
  ('new-direction', 'st-joseph-mn', '+13202576058', '{}'),
  ('north-central-distributing', 'st-joseph-mn', '+18008928561', '{}'),
  ('north-table', 'st-joseph-mn', '+19524655931', '{}'),
  ('northland-park', 'st-joseph-mn', null, '{}'),
  ('oasis-bar-pit', 'st-joseph-mn', '+13205555555', '{}'),
  ('one-hour-heating-air-conditioning', 'st-joseph-mn', '3202476607', '{}'),
  ('outlet-bait-tackle', 'st-joseph-mn', '+18002665134', '{}'),
  ('paquin-seasonal-self-storage', 'st-joseph-mn', '+13202679067', '{}'),
  ('party-bus', 'st-joseph-mn', '+13202930670', '{}'),
  ('paul-eisenschenk-lakeplace-com', 'st-joseph-mn', '(320) 293-9585', '{}'),
  ('paul-kollmann-monuments', 'st-joseph-mn', '+16128069695', '{}'),
  ('perfect-fit', 'st-joseph-mn', '3208287788', '{}'),
  ('petrek-law-office', 'st-joseph-mn', '+13202711113', '{}'),
  ('pipers-plumbing', 'st-joseph-mn', '13203630379', array['Piper''s Inc of St. Cloud', 'Pipers Inc Of St Cloud', 'Pipers Inc of St Cloud']),
  ('powerhouse-outdoor-equipment', 'st-joseph-mn', '+13203637478', array['Powerhouse Inc']),
  ('prairiescapes', 'st-joseph-mn', '+13203335931', '{}'),
  ('precise-heating-c-plumbing-refrigeration', 'st-joseph-mn', '13203637401', array['Precise Refrigeration', 'Precise Refrigeration Heating']),
  ('precision-motorsports', 'st-joseph-mn', '+13203634637', array['Precision Motor Sports', 'Precision Propeller & Cycle']),
  ('premier-stone-design', 'st-joseph-mn', '+13202508492', '{}'),
  ('pristine-environmental', 'st-joseph-mn', '13205294035', '{}'),
  ('pro-tech-forklift-service', 'st-joseph-mn', '3203637474', '{}'),
  ('promotional-resources', 'st-joseph-mn', '+18663630177', '{}'),
  ('quill-disc', 'st-joseph-mn', '3206403271', array['Patents Minnesota']),
  ('r-js-auto-repair', 'st-joseph-mn', '(320) 363-4540', '{}'),
  ('resurrection-lutheran-church', 'st-joseph-mn', '+13203634232', '{}'),
  ('rivers-bend-cottage-homes', 'st-joseph-mn', '3206569324', '{}'),
  ('roadway-sport-n-trailer', 'st-joseph-mn', '+13203638430', '{}'),
  ('rockhouse-productions', 'st-joseph-mn', '+13203631000', '{}'),
  ('rocky-acre-gardens', 'st-joseph-mn', '+13202507928', '{}'),
  ('roger-tamm-photography', 'st-joseph-mn', '+13203637406', array['R Tamm Photography']),
  ('rolling-ridge-wedding-event-center', 'st-joseph-mn', '+13202577755', array['Rolling Ridge']),
  ('ross-nesbit-agencies', 'st-joseph-mn', '3203637350', array['Ross Nesbit Agencies St. Joseph']),
  ('rothstein-christmas-tree-farm', 'st-joseph-mn', '+13203639499', '{}'),
  ('rpm-athletics', 'st-joseph-mn', '13205570707', '{}'),
  ('russell-eyecare-associates', 'st-joseph-mn', '13204334326', '{}'),
  ('rustic-river-gear', 'st-joseph-mn', '3203631065', '{}'),
  ('saint-johns-abbey', 'st-joseph-mn', null, '{}'),
  ('sams-outdoor-more', 'st-joseph-mn', '+13205570090', '{}'),
  ('scenic-specialties-landscape-professiona', 'st-joseph-mn', '+13203637479', array['Pond Shop', 'Scenic Specialties Landscape']),
  ('scheels-athletic-complex', 'st-joseph-mn', null, '{}'),
  ('scherer-trucking-sons', 'st-joseph-mn', '+13203638846', '{}'),
  ('scott-investigation', 'st-joseph-mn', '(320) 363-7559', '{}'),
  ('sentry-bank', 'st-joseph-mn', '+13203637721', array['First State Bank of St. Joseph']),
  ('serenity-place-on-7th', 'st-joseph-mn', '+13202713400', '{}'),
  ('sheryl-matters-massage', 'st-joseph-mn', null, '{}'),
  ('sisters', 'st-joseph-mn', '+13202829598', array['Sisters & Co. Consignment Boutique']),
  ('six-twelve-boutique', 'st-joseph-mn', '+13202375683', '{}'),
  ('sju', 'st-joseph-mn', null, array['SJU', 'Saint John''s Campus', 'Saint John''s School of Theology']),
  ('snap-fitness', 'st-joseph-mn', '+13203637757', array['Snap Fitness St. Joseph', 'St. Joseph, MN']),
  ('solar-nails-of-st-joseph', 'st-joseph-mn', '+13202713117', array['J L Nails']),
  ('sound-connection', 'st-joseph-mn', '3202711916', '{}'),
  ('spectrum-supply', 'st-joseph-mn', '3202533305', '{}'),
  ('speedway', 'st-joseph-mn', null, '{}'),
  ('st-benedicts-art-heritage', 'st-joseph-mn', '+13203637098', array['Art & Heritage Place', 'St Benedicts Art & Heritage']),
  ('st-cloud-acoustics', 'st-joseph-mn', '8552082830', '{}'),
  ('st-cloud-area-school-district-742', 'st-joseph-mn', null, array['ISD 742', 'District Administration Office']),
  ('st-joe-mini-storage', 'st-joseph-mn', '+13203634953', '{}'),
  ('st-joe-rod-gun-club', 'st-joseph-mn', null, array['St. Joe Rod and Gun Club boat launch']),
  ('st-john-baptist-parish', 'st-joseph-mn', '+13203632569', array['St. John the Baptist Church', 'St. John''s Parish Center']),
  ('st-joseph-blockhouse', 'st-joseph-mn', null, '{}'),
  ('st-joseph-catholic-school', 'st-joseph-mn', '+13203637769', array['St Joseph Laboratory School', 'St. Joseph Laboratory School']),
  ('st-joseph-community-food-shelf', 'st-joseph-mn', '+14782132700', '{}'),
  ('st-joseph-equine-clinic', 'st-joseph-mn', '+13203634908', array['St. Joseph Cold Spring Vet']),
  ('st-joseph-farmers-market', 'st-joseph-mn', null, '{}'),
  ('st-joseph-government-center', 'st-joseph-mn', null, array['City Hall', 'St. Joseph City Hall']),
  ('st-joseph-laundromat', 'st-joseph-mn', '+13203634953', '{}'),
  ('st-joseph-manufactured-home-community', 'st-joseph-mn', '+13203631004', array['W J Properties']),
  ('st-joseph-plumbing-heating-irrigation', 'st-joseph-mn', '(320) 363-7224', array['St. Joseph Plumbing & Heating']),
  ('st-joseph-township-hall', 'st-joseph-mn', '+13203638825', array['St. Joseph Town Hall']),
  ('st-joseph-trailhead-of-lake-wobegon-trai', 'st-joseph-mn', '+13202939364', array['Lake Wobegon Trail']),
  ('st-wendel-tamarack-bog-scientific-natura', 'st-joseph-mn', '6512595800', '{}'),
  ('steves-landscape-service', 'st-joseph-mn', '(320) 333-5931', array['Steve''s Landscape Services', 'Steve''s Landscape Service']),
  ('strack-construction', 'st-joseph-mn', '13202515933', '{}'),
  ('straight-square-distributing', 'st-joseph-mn', '13203634107', '{}'),
  ('subway', 'st-joseph-mn', null, '{}'),
  ('sunset-manufacturing-sunset-equipment', 'st-joseph-mn', '18003283841', array['Sunset Equipment And Supply', 'Sunset Equipment Supply', 'Sunset Equipment and Supply', 'Sunset Manufacturing Co']),
  ('t-r-glass-woodworks', 'st-joseph-mn', '+13203631486', '{}'),
  ('tamarack-materials', 'st-joseph-mn', '3203634442', array['Tamarack Materials Northland']),
  ('tanner-systems', 'st-joseph-mn', '+18004616454', '{}'),
  ('tastefully-simple-independent-consultant', 'st-joseph-mn', '(320) 363-1009', array['Tastefully Simple Independent']),
  ('tcc-materials', 'st-joseph-mn', '13203634671', array['Borgert Products Inc', 'Bremix', 'King of Hearths', 'Amcon Block & Precast']),
  ('tmt-integrity-flooring', 'st-joseph-mn', '+13203637926', array['TMT Vintage LLC']),
  ('traut-companies', 'st-joseph-mn', '+13202515090', '{}'),
  ('truck-accessories-direct', 'st-joseph-mn', '+13205574394', array['North Central Distributing']),
  ('truck-trailer-24hr-mobile-repair', 'st-joseph-mn', '3202913202', '{}'),
  ('two-bits-mens-grooming-salon', 'st-joseph-mn', '+13204692861', '{}'),
  ('unwind', 'st-joseph-mn', '+13203044873', array['Unwind: Craniosacral, Myofascial, Lactation Clinic', 'Unwind: Collaborative Healing Center']),
  ('us-army-reserve-training', 'st-joseph-mn', '+13202517942', array['Saint Joseph Deers Office']),
  ('v-twin-tavern', 'st-joseph-mn', null, '{}'),
  ('victory-nutrition', 'st-joseph-mn', null, '{}'),
  ('w-gohman-construction', 'st-joseph-mn', '+13203637781', array['Artistic Stone & Concrete']),
  ('well', 'st-joseph-mn', null, '{}'),
  ('wendy-loso', 'st-joseph-mn', '+13209805920', array['Wendy Loso Central MN Realty']),
  ('west-apartments', 'st-joseph-mn', '+13202711222', '{}'),
  ('whitby-gift-shop-gallery', 'st-joseph-mn', '(320) 363-7113', array['Art and Heritage Place | Whitby Gift Shop and Gallery/Haehn Museum']),
  ('whole-you-wellness-collective', 'st-joseph-mn', '+13204062888', array['The Whole You Wellness Collective-Trisha Kubasek LLC']),
  ('wildwood-ranch-maple-syrup', 'st-joseph-mn', '3202487784', '{}'),
  ('winters-family-chiropractic', 'st-joseph-mn', '+13202020284', '{}'),
  ('yamry-construction', 'st-joseph-mn', '+13203634159', '{}')
on conflict (entry_id) do update set town = excluded.town, phone = excluded.phone, other_names = excluded.other_names;
