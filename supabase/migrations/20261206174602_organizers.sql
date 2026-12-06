-- Organizers (BP app docs/plans/business-accounts, ticket 08; Jesse, 2026-12-05, Launch grill Q20): whoever puts on
-- Events with no spot of its own (a festival, a nonprofit, a club) gets a page like a Place's and the same Claim.
--
-- An Organizer is a `town_pages` row with `organizer` set, not a new page type: followed as `page`, drawn by the app's
-- TownPageView, and named as its Events' host by `private.card_host` already (a page whose source name is the Event's
-- comes before the Event's venue). The Event keeps its Place as where it is.
--
--   town_pages.organizer, entry_id, about, links   what an Organizer's page shows beyond a page's: its registry id
--                                                  (its logo and photos, as a Place's), About and links.
--   town_page(town, slug)                          also sends organizer, about, links, logo, claimable and email_domain.
--   claim_page(page, typed)                        a Claim on an Organizer's page, waiting, as claim_place's.
--   send_claim_code, check_claim_code              unchanged for the owner: the code goes to an email at the page's own
--                                                  website domain, under the same rules as a Place's.
--   runs_page(page)                                does this account run this Organizer's page?
--
-- decide_claim, unlink_place and delete account work on any Claim already. The 21 Organizer rows are at the end.

alter table public.town_pages
  add column if not exists organizer boolean not null default false,  -- puts on Events with no spot of its own
  add column if not exists entry_id  text,                            -- its registry id, when it has one
  add column if not exists about     text,                            -- its own words, as a Place's About
  add column if not exists links     jsonb not null default '[]';     -- [{kind, url}], website first, as places.links

-- A page's Events are those under its source name, and the host mark finds a page by it: two pages of one Town must
-- not share one.
create unique index if not exists town_pages_one_source on public.town_pages (town, lower(source_name));

-- 20261206170529_place_claims.sql's own_domain, for a Place or an Organizer's page: the home of a site that isn't a
-- shared host, listed by no other open Place or page. Else null.
create or replace function private.claim_domain(p_kind text, p_target text)
returns text
language sql
stable
set search_path = ''
as $$
  with link as (
    select 'place'::text as kind, p.entry_id as target, l ->> 'url' as url
    from public.places p
    cross join lateral jsonb_array_elements(coalesce(p.links, '[]')) l
    where p.closed_at is null and l ->> 'kind' = 'website'
    union all
    select 'page', g.id::text, l ->> 'url'
    from public.town_pages g
    cross join lateral jsonb_array_elements(g.links) l
    where l ->> 'kind' = 'website'
  ), site as (
    select k.kind, k.target,
           regexp_replace(lower(substring(k.url from '^https?://([^/?#:]+)')), '^www\.', '') as host,
           coalesce(nullif(substring(k.url from '^https?://[^/?#]+(/[^?#]*)'), ''), '/') as path
    from link k
  )
  select s.host
  from site s
  where s.kind = p_kind and s.target = p_target and s.path = '/' and s.host like '%.%'
    and not exists (select 1 from unnest(array['facebook.com', 'instagram.com', 'linktr.ee', 'wixsite.com',
          'squarespace.com', 'square.site', 'godaddysites.com', 'weebly.com', 'wordpress.com', 'blogspot.com',
          'business.site', 'google.com', 'vagaro.com', 'massagetherapy.com', 'clientsecure.me', 'restaurant888.com',
          'gmail.com', 'yahoo.com', 'outlook.com', 'hotmail.com', 'aol.com', 'icloud.com']) d
                    where s.host = d or s.host like '%.' || d)
    and (select count(distinct (o.kind, o.target)) from site o where o.host = s.host) = 1
  limit 1
$$;

-- The match's email domain is the same one (`match_places` asks it).
create or replace function private.own_domain(p_entry text)
returns text
language sql
stable
set search_path = ''
as $$
  select private.claim_domain('place', p_entry)
$$;

-- Who may Claim: a real account, 18 or older (Jesse, 2026-11-20), by the birthday given at sign-up.
create or replace function private.check_claimer()
returns void
language plpgsql
stable
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.is_real_account() then
    raise exception 'claim_needs_account' using errcode = '42501';
  end if;
  if not exists (select 1 from public.town_profiles t
                 where t.user_id = auth.uid() and t.birthday <= current_date - interval '18 years') then
    raise exception 'claim_owner_age';
  end if;
end;
$$;

-- 20261206170529_place_claims.sql's claim_place after its checks, for a Place or a page: one waiting Claim an account,
-- a new pick replacing it; never on what this account was turned down for or removed from, what someone runs, or
-- while this account runs something.
create or replace function private.start_claim(p_kind text, p_target text, p_typed text, p_phone_match boolean)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if exists (select 1 from public.place_claims c where c.user_id = me and c.kind = p_kind and c.target = p_target
             and c.state in ('turned_down', 'removed')) then
    raise exception 'claim_turned_down';
  end if;
  if exists (select 1 from public.place_claims c where c.kind = p_kind and c.target = p_target and c.state = 'linked') then
    raise exception 'claim_taken';
  end if;
  if exists (select 1 from public.place_claims c where c.user_id = me and c.state = 'linked') then
    raise exception 'claim_one_place';
  end if;
  update public.place_claims set typed = coalesce(p_typed, typed)
  where user_id = me and state = 'waiting' and kind = p_kind and target = p_target;
  if found then return 'waiting'; end if;
  delete from public.place_claims where user_id = me and state = 'waiting';
  insert into public.place_claims (user_id, kind, target, typed, phone_match)
  values (me, p_kind, p_target, p_typed, p_phone_match);
  return 'waiting';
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
  v_phone text;
begin
  perform private.check_claimer();
  select f.phone into v_phone
  from public.places p join public.place_facts f on f.entry_id = p.entry_id
  where p.entry_id = p_entry and p.closed_at is null;
  if not found then raise exception 'claim_no_place'; end if;
  return private.start_claim('place', p_entry, p_typed,
                             coalesce(private.my_phone() = private.phone_key(v_phone), false));
end;
$$;

-- A Claim on an Organizer's page. No phone to match: a page lists none.
create or replace function public.claim_page(p_page uuid, p_typed text default null)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  perform private.check_claimer();
  if not exists (select 1 from public.town_pages g where g.id = p_page and g.organizer) then
    raise exception 'claim_no_page';
  end if;
  return private.start_claim('page', p_page::text, p_typed, false);
end;
$$;

-- 20261206170529_place_claims.sql's, the domain and the name for a page too.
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
  v_domain := private.claim_domain(c.kind, c.target);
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
  perform private.send_code_email(v_email, v_code,
    case c.kind when 'place' then (select p.name from public.places p where p.entry_id = c.target)
                else (select g.name from public.town_pages g where g.id::text = c.target) end);
  return v_email;
end;
$$;

create or replace function public.runs_page(p_page uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.place_claims c
                 where c.user_id = auth.uid() and c.kind = 'page' and c.target = p_page::text and c.state = 'linked')
$$;

-- 20261130040246_who_may_see_an_event.sql's, with an Organizer's fields.
create or replace function public.town_page(p_town text, p_slug text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', p.id, 'name', p.name, 'kind', p.kind, 'picture', p.picture, 'picture_kind', p.picture_kind,
    'picture_credit', p.picture_credit,
    -- An Organizer's page (business-accounts 08): its logo from its registry entry, About and links as a Place's, and
    -- whether "Is this your page?" shows (nobody runs it yet).
    'organizer', p.organizer, 'about', p.about, 'links', p.links,
    'logo', (select jsonb_build_object('url', ph.url, 'hue', ph.hue) from public.place_photos ph
             where ph.entry_id = p.entry_id and ph.status = 'live' and ph.kind = 'logo' order by ph.position limit 1),
    'claimable', p.organizer and not exists (select 1 from public.place_claims c
                                             where c.kind = 'page' and c.target = p.id::text and c.state = 'linked'),
    -- The domain its email code goes to, for the proof step; null when it has no website of its own.
    'email_domain', case when p.organizer then private.claim_domain('page', p.id::text) end,
    'events', coalesce((
      with mine as (
        select array(
          select e.id
          from public.club_events e
          where lower(e.source_name) = lower(p.source_name) and e.status = 'approved' and e.cancelled_at is null
            and not e.followers_only and e.event_date >= (now() at time zone 'America/Chicago')::date) as ids
      ),
      y as (
        select e.id, e.title, e.event_date, e.start_time, e.location
        from public.club_events e
        where e.id in (select s.id from mine m, private.events_shown_to(m.ids, now(), false) s(id))
        order by e.event_date, e.start_time
        limit 10
      )
      select jsonb_agg(x order by x ->> 'date', x ->> 'time')
      from (
        select jsonb_build_object('id', y.id, 'title', y.title, 'date', y.event_date, 'time', y.start_time,
                                  'location', y.location, 'recurrence', c.card ->> 'recurrence', 'card', c.card) as x
        -- The Event card, asked once for the list (inside-cards 27): the Event page's heart and the rest.
        from y left join private.event_cards(array(select y.id from y)) c on c.id = y.id
      ) z), '[]'::jsonb),
    'boards', coalesce((
      select jsonb_agg(jsonb_build_object(
        'id', b.id, 'name', b.name,
        'following', exists (select 1 from public.town_follows f where f.follower_id = auth.uid()
                             and f.target_type = 'board' and f.target_id = b.id),
        'next', (select jsonb_build_object('date', e.event_date, 'time', e.start_time)
                 from public.club_events e
                 where e.source_name = b.city_name and e.importance = 1 and e.status = 'approved'
                   and e.cancelled_at is null and e.event_date >= (now() at time zone 'America/Chicago')::date
                   and public.meeting_board(e) = b.id
                 order by e.event_date, e.start_time
                 limit 1)) order by b.name)
      from public.city_boards b
      where b.town = p.town and b.city_name = p.source_name), '[]'::jsonb))
  from public.town_pages p
  where p.town = p_town and p.slug = p_slug
$$;


-- The 21 hosts on the list Jesse said yes to (2026-12-06, "yes to all three"; BP app business-accounts/assets/
-- 08-organizer-hosts.md). Each page's source name is the one its Events arrive under. Logo, photo, About and the other
-- links come after, each live once two separate agent checks agree (Jesse's same yes): only the two registry websites
-- go in here.
insert into public.town_pages (town, slug, name, kind, source_name, organizer, entry_id, links) values
  ('st-joseph-mn', 'joetown-winterwalk-festival', 'JoeTown WinterWalk Festival', 'Winter festival', 'JoeTown WinterWalk Festival', true, null, '[]'),
  ('st-joseph-mn', 'millstream-arts-festival', 'Millstream Arts Festival', 'Arts festival', 'Millstream Arts Festival', true, 'millstream-arts-festival', '[{"kind": "website", "url": "https://www.millstreamartsfestival.org/"}]'),
  ('st-joseph-mn', 'rock-for-alzheimers', 'Rock for Alzheimers', 'Benefit concert', 'Rock for Alzheimers', true, 'alzheimers-for-rock', '[{"kind": "website", "url": "https://www.rock4alz.com/"}]'),
  ('st-joseph-mn', 'the-hero-and-the-villain', 'The Hero and The Villain', 'Band', 'The Hero and The Villain', true, null, '[]'),
  ('st-joseph-mn', 'run-beer-repeat', 'Run Beer Repeat', 'Run club', 'Run Beer Repeat - Saint Cloud', true, null, '[]'),
  ('st-joseph-mn', 'st-cloud-symphony-orchestra', 'St. Cloud Symphony Orchestra', 'Orchestra', 'St. Cloud Symphony Orchestra', true, null, '[]'),
  ('st-joseph-mn', 'central-minnesota-americana-music-venues', 'Central Minnesota Americana Music Venues', 'Concert series', 'Central Minnesota Americana Music Venues', true, null, '[]'),
  ('st-joseph-mn', 'stma-youth-hockey-association', 'STMA Youth Hockey Association', 'Youth hockey', 'STMA Youth Hockey Association', true, null, '[]'),
  ('st-joseph-mn', 'moxie-events', 'Moxie Events', 'Concert promoter', 'Moxie Events', true, null, '[]'),
  ('st-joseph-mn', 'minnesota-center-chorale', 'Minnesota Center Chorale', 'Choir', 'Minnesota Center Chorale', true, null, '[]'),
  ('st-joseph-mn', 'macdowell-male-chorus', 'MacDowell Male Chorus', 'Choir', 'MacDowell Male Chorus', true, null, '[]'),
  ('st-joseph-mn', 'traditional-values-foundation', 'Traditional Values Foundation', 'Nonprofit', 'TVF MN', true, null, '[]'),
  ('st-joseph-mn', 'great-river-chorale', 'Great River Chorale', 'Choir', 'Great River Chorale', true, null, '[]'),
  ('st-joseph-mn', 'chamber-music-society-of-saint-cloud', 'Chamber Music Society of Saint Cloud', 'Concert series', 'Chamber Music Society of Saint Cloud', true, null, '[]'),
  ('st-joseph-mn', 'trivia-mafia', 'Trivia Mafia', 'Trivia nights', 'Trivia Mafia', true, null, '[]'),
  ('st-joseph-mn', 'jindo-music-bingo', 'Jindo Music Bingo', 'Music bingo', 'Jindo Music Bingo - Minnesota Events & Community', true, null, '[]'),
  ('st-joseph-mn', 'paint-and-sip-minnesota', 'Paint & Sip Minnesota', 'Craft classes', 'Paint & Sip Minnesota', true, null, '[]'),
  ('st-joseph-mn', 'stone-road', 'Stone Road', 'Band', 'Stone Road', true, null, '[]'),
  ('st-joseph-mn', 'nordic-ski-club-of-central-minnesota', 'Nordic Ski Club of Central Minnesota', 'Ski club', 'Nordic Ski Club of Central Minnesota', true, null, '[]'),
  ('st-joseph-mn', '13th-senate-district-dfl', '13th Senate District DFL', 'Political party', '13th Senate District DFL', true, null, '[]'),
  ('st-joseph-mn', 'minnesota-prescribed-fire-council', 'Minnesota Prescribed Fire Council', 'Council', 'Minnesota Prescribed Fire Council', true, null, '[]')
on conflict (town, slug) do nothing;

revoke execute on function private.claim_domain(text, text), private.check_claimer(),
  private.start_claim(text, text, text, boolean) from public, anon, authenticated;
revoke execute on function public.claim_page(uuid, text), public.runs_page(uuid) from public, anon;
grant execute on function public.claim_page(uuid, text), public.runs_page(uuid) to authenticated;
