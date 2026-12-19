-- BP app codebase-health-4 01: a Place's picture, one rule in the database.
--
-- `private.entry_picture` (its logo, else Search's logo, else its photo; codebase-health-3 21) already gives the
-- Town card, the host mark, `my_follows`' Places and `place_mark`. A page's picture is `private.page_picture`
-- below: the Town card's page rule (`card_host`), now one function. Every other read that gives the app a Place's
-- or a page's picture calls one of the two instead of its own rungs:
--   my_follows' pages, card_host's pages, post_poster's page branch: page_picture.
--   match_places, match_pages: entry_picture / page_picture, with the picture's kind beside it (`picture_kind`), so
--     the business setup draws a logo as a logo and a photo as a photo.
--   review_claims: entry_picture / page_picture, not the map pin (`places.logo_url`).
--   town_page's `logo`: page_picture when it is a logo.
--   page_mark: an Owner's own page, as place_mark is an Owner's own Place.
--
-- Roll back: re-run the definitions in 20261211024352_place_mark.sql (my_follows), 20261205200715_calendar_host_once.sql
-- (card_host), 20261207174702_post_as_place.sql (post_poster), 20261206170529_place_claims.sql (match_places),
-- 20261207034250_match_pages.sql (match_pages), 20261208050807_claims_in_review.sql (review_claims) and
-- 20261206201538_college_school_profiles.sql (town_page); drop public.page_mark(uuid), private.page_picture(uuid).

-- A page's picture, as its Town card's host mark shows it: the Town's own page the app's Town logo; else the picture
-- of the Place its Events' source name is (`host_picture`, which falls back to the page's own registry entry); else
-- the page's own picture. {url, kind}; url null: its letter.
create or replace function private.page_picture(p_page uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case when pg.picture_kind = 'town' then jsonb_build_object('url', null, 'kind', 'town')
              else coalesce(private.host_picture(pg.source_name, pg.entry_id),
                            case when pg.picture is not null
                                 then jsonb_build_object('url', pg.picture, 'kind', pg.picture_kind) end) end
  from public.town_pages pg
  where pg.id = p_page
$$;

revoke execute on function private.page_picture(uuid) from public;
grant execute on function private.page_picture(uuid) to anon, authenticated;

-- An Owner's own page's mark, as `place_mark` is a Place's: You, Switch and New post show it.
create or replace function public.page_mark(p_page uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select private.page_picture(p_page)
$$;

revoke execute on function public.page_mark(uuid) from public;
grant execute on function public.page_mark(uuid) to anon, authenticated;

-- 20261211024352_place_mark.sql's my_follows; a page's picture now page_picture.
create or replace function public.my_follows()
returns table (target_type text, target_id uuid, name text, kind text, picture text, picture_kind text)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
begin
  return query
    select x.* from (
      select 'profile'::text, t.target_id, p.display_name, null::text,
             case when p.avatar_url like 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/avatars/'
                                         || p.user_id::text || '/%' then p.avatar_url end,
             'photo'::text
      from public.town_follows t
      join public.town_profiles p on p.user_id = t.target_id
      where t.follower_id = me and t.target_type = 'profile' and private.findable(t.target_id)
      union all
      select 'place'::text, t.target_id, pl.name, pl.primary_type, pic ->> 'url', pic ->> 'kind'
      from public.town_follows t
      join public.places pl on pl.id = t.target_id
      cross join lateral (select private.entry_picture(pl.entry_id) as pic) pp
      where t.follower_id = me and t.target_type = 'place'
      union all
      select 'team'::text, t.target_id, tm.short_name, 'team'::text, tm.logo_url, 'logo'::text
      from public.town_follows t
      join public.teams tm on tm.uuid = t.target_id
      where t.follower_id = me and t.target_type = 'team'
      union all
      select 'page'::text, t.target_id, pg.name, pg.kind, pic ->> 'url', pic ->> 'kind'
      from public.town_follows t
      join public.town_pages pg on pg.id = t.target_id
      cross join lateral (select private.page_picture(pg.id) as pic) pp
      where t.follower_id = me and t.target_type = 'page'
      union all
      select 'board'::text, t.target_id, b.name, b.city_name, null::text, null::text
      from public.town_follows t
      join public.city_boards b on b.id = t.target_id
      where t.follower_id = me and t.target_type = 'board'
    ) x (target_type, target_id, name, kind, picture, picture_kind)
    order by lower(x.name), x.target_id;
end;
$$;

-- 20261205200715_calendar_host_once.sql's card_host; a page's picture now page_picture (the same rule, now one).
create or replace function private.card_host(p_board uuid, p_source text, p_by uuid, p_place text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object('target_type', h.target_type, 'target_id', h.target_id, 'name', h.name, 'kind', h.kind,
                            'picture', h.picture, 'picture_kind', h.picture_kind)
  from (
      select 'board'::text, b.id, b.name, b.city_name, null::text, null::text, 0
      from public.city_boards b
      where b.id = p_board
      union all
      -- The City's own meetings name the City; every other page of the Event's source comes before its venue.
      select 'page'::text, pg.id, pg.name, pg.kind, pic ->> 'url', pic ->> 'kind', case pg.slug when 'city' then 1 else 3 end
      from public.town_pages pg
      cross join lateral (select private.page_picture(pg.id) as pic) pp
      where lower(pg.source_name) = lower(p_source)
      union all
      select 'profile'::text, p.user_id, p.display_name, null::text, p.avatar_url, 'photo'::text, 2
      from public.town_profiles p
      where p.user_id = p_by and private.findable(p_by)
      union all
      -- The place the card's mark is, found by the source's name as `private.host_picture` finds it, then the venue.
      select 'place'::text, pl.id, pl.name, pl.primary_type, pic ->> 'url', pic ->> 'kind', 4
      from public.places pl
      cross join lateral (select private.entry_picture(pl.entry_id) as pic) pp
      where pl.entry_id = coalesce((select h.entry_id from public.host_entries h where h.name = p_source),
                                   (select s.entry_id from public.sources s where s.name = p_source
                                     order by s.entry_id limit 1))
      union all
      -- A school's own Event: the school's page, with the card's picture (inside-cards 33).
      select 'team'::text, t.uuid, coalesce(t.school_name, t.name), null::text, coalesce(pic ->> 'url', t.logo_url),
             case when pic ->> 'url' is not null then pic ->> 'kind' when t.logo_url is not null then 'logo' end, 5
      from public.teams t
      cross join lateral (select private.host_picture(p_source, null) as pic) pp
      where t.local and lower(p_source) in (select lower(n) from unnest(t.school_name || t.aliases) n)
      union all
      select 'place'::text, pl.id, pl.name, pl.primary_type, pic ->> 'url', pic ->> 'kind', 6
      from public.places pl
      cross join lateral (select private.entry_picture(pl.entry_id) as pic) pp
      where pl.entry_id = p_place
      order by 7, 3
      limit 1
    ) h (target_type, target_id, name, kind, picture, picture_kind, rank)
$$;

-- 20261207174702_post_as_place.sql's post_poster; a page's picture now page_picture.
create or replace function private.post_poster(p_user uuid, p_tagged uuid[], p_place text, p_page uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select case
    when p_place is not null then (
      select jsonb_build_object('id', pl.id, 'name', pl.name, 'photo', pic ->> 'url', 'tagged', '[]'::jsonb,
                                'as', 'place', 'runs', private.runs_as(auth.uid(), p_place, null),
                                'host', jsonb_build_object('target_type', 'place', 'target_id', pl.id, 'name', pl.name,
                                                           'kind', pl.primary_type, 'picture', pic ->> 'url',
                                                           'picture_kind', pic ->> 'kind'))
      from public.places pl
      cross join lateral (select private.entry_picture(pl.entry_id) as pic) pp
      where pl.entry_id = p_place
      order by pl.closed_at nulls first
      limit 1)
    when p_page is not null then (
      select jsonb_build_object('id', pg.id, 'name', pg.name, 'photo', pic ->> 'url', 'tagged', '[]'::jsonb,
                                'as', 'page', 'runs', private.runs_as(auth.uid(), null, p_page),
                                'host', jsonb_build_object('target_type', 'page', 'target_id', pg.id, 'name', pg.name,
                                                           'kind', pg.kind, 'picture', pic ->> 'url',
                                                           'picture_kind', pic ->> 'kind'))
      from public.town_pages pg
      cross join lateral (select private.page_picture(pg.id) as pic) pp
      where pg.id = p_page)
    else private.post_poster(p_user, p_tagged)
  end
$$;

-- 20261206170529_place_claims.sql's match_places; its picture now entry_picture, with its kind (a new last column).
drop function public.match_places(text, text);
create function public.match_places(p_town text, p_name text)
returns table (entry_id text, name text, address text, logo_url text, email_domain text, phone_match boolean,
               picture_kind text)
language sql
stable
security definer
set search_path = ''
as $$
  with typed as (
    select private.name_key(p_name) as t, private.my_phone() as phone
  ), scored as (
    select p.entry_id, p.name, p.address,
           coalesce(typed.phone = private.phone_key(f.phone), false) as phone_match,
           (select max(extensions.word_similarity(typed.t, k) + extensions.similarity(typed.t, k))
            from unnest(p.name || f.other_names) n, private.name_key(n) k
            where typed.t <> '') as score
    from typed, public.places p
    join public.place_facts f on f.entry_id = p.entry_id
    where f.town = p_town and p.closed_at is null
      and not exists (select 1 from public.place_claims c
                      where c.kind = 'place' and c.target = p.entry_id and c.state = 'linked')
  ), top as (
    select s.* from scored s
    where s.phone_match or s.score >= 0.6
    order by s.phone_match desc, s.score desc nulls last, s.name
    limit 5
  )
  select t.entry_id, t.name, t.address, pic ->> 'url', private.own_domain(t.entry_id), t.phone_match, pic ->> 'kind'
  from top t
  cross join lateral (select private.entry_picture(t.entry_id) as pic) pp
  order by t.phone_match desc, t.score desc nulls last, t.name
$$;

revoke execute on function public.match_places(text, text) from public, anon;
grant execute on function public.match_places(text, text) to authenticated, service_role;

-- 20261207034250_match_pages.sql's match_pages; its picture now page_picture, with its kind (a new last column).
drop function public.match_pages(text, text);
create function public.match_pages(p_town text, p_name text)
returns table (entry_id text, name text, address text, logo_url text, email_domain text, phone_match boolean, page boolean,
               picture_kind text)
language sql
stable
security definer
set search_path = ''
as $$
  with typed as (
    select private.name_key(p_name) as t
  ), scored as (
    select g.id, g.name, g.kind,
           extensions.word_similarity(typed.t, private.name_key(g.name))
             + extensions.similarity(typed.t, private.name_key(g.name)) as score
    from typed, public.town_pages g
    where g.town = p_town and g.organizer and typed.t <> ''
      and not exists (select 1 from public.place_claims c
                      where c.kind = 'page' and c.target = g.id::text and c.state = 'linked')
  ), top as (
    select s.* from scored s
    where s.score >= 0.6
    order by s.score desc, s.name
    limit 5
  )
  select t.id::text, t.name, t.kind, pic ->> 'url', private.claim_domain('page', t.id::text), false, true, pic ->> 'kind'
  from top t
  cross join lateral (select private.page_picture(t.id) as pic) pp
  order by t.score desc, t.name
$$;

revoke execute on function public.match_pages(text, text) from public, anon;
grant execute on function public.match_pages(text, text) to authenticated, service_role;

-- 20261208050807_claims_in_review.sql's review_claims; its picture now the Place's or page's, not the map pin.
create or replace function public.review_claims()
returns table (id uuid, state text, kind text, target text, place text, logo text, phone text, who text, typed text,
               rung text, code_email text, proof text, created_at timestamptz, decided_at timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then raise exception 'claim_admin_only' using errcode = '42501'; end if;
  return query
    select c.id, c.state, c.kind, c.target,
           coalesce(p.name, g.name),
           case c.kind when 'place' then private.entry_picture(c.target) ->> 'url'
                       else private.page_picture(g.id) ->> 'url' end,
           case when c.state = 'waiting' then private.phone_key(f.phone) end,
           coalesce(nullif(btrim(concat_ws(' ', btrim(t.first_name), btrim(t.last_name))), ''), btrim(t.display_name)),
           c.typed,
           case when c.state <> 'waiting' then null
                when k.claim_id is null then
                  case when private.claim_domain(c.kind, c.target) is null then 'no_site' else 'skipped' end
                when k.tries >= 5 then 'tries'
                when k.expires_at < now() then 'ran_out'
                else 'live' end,
           case when c.state = 'waiting' then k.email end,
           c.proof, c.created_at, c.decided_at
    from public.place_claims c
    left join public.places p on c.kind = 'place' and p.entry_id = c.target
    left join public.town_pages g on c.kind = 'page' and g.id::text = c.target
    left join public.place_facts f on c.kind = 'place' and f.entry_id = c.target
    left join public.town_profiles t on t.user_id = c.user_id
    left join private.claim_codes k on k.claim_id = c.id
    where c.state in ('waiting', 'linked')
    order by c.state desc, case when c.state = 'waiting' then c.created_at end, c.decided_at desc;
end;
$$;

-- 20261206201538_college_school_profiles.sql's town_page; its `logo` now page_picture when that is a logo.
create or replace function public.town_page(p_town text, p_slug text)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', p.id, 'name', p.name, 'kind', p.kind,
    -- Its own live photo first, by its registry id, as a Place's (business-accounts 08); else the page's own picture.
    'picture', coalesce(cover.url, p.picture),
    'picture_kind', case when cover.url is not null then 'photo' else p.picture_kind end,
    'picture_credit', case when cover.url is not null then cover.credit else p.picture_credit end,
    -- An Organizer's page (business-accounts 08): its logo from its registry entry, About and links as a Place's, and
    -- whether "Is this your page?" shows (nobody runs it yet).
    'organizer', p.organizer, 'about', p.about, 'links', p.links,
    -- Its mark when that is a logo (`private.page_picture`, the one rule; codebase-health-4 01).
    'logo', case when mark ->> 'kind' = 'logo' and mark ->> 'url' is not null
                 then jsonb_build_object('url', mark ->> 'url', 'hue', mark -> 'hue') end,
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
  cross join lateral (select private.page_picture(p.id) as mark) mk
  left join lateral (select ph.url, ph.credit from public.place_photos ph
                     where ph.entry_id = p.entry_id and ph.status = 'live' and ph.kind = 'photo'
                     order by ph.position limit 1) cover on true
  where p.town = p_town and p.slug = p_slug
$$;
