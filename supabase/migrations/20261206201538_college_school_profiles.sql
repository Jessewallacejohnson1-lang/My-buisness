-- The six College pages and two School pages get their profile as a Place does (BP app business-accounts 12; Jesse,
-- 2026-12-06: "yes to both"). Each page names its registry entry (logo and cover come from it, by entry id). Links
-- and About only where two separate agent checks found the same, About word for word from its own page (read again
-- here). CSB SJU and its Campus Events are the joint calendar's entry; the School of Theology is SJU's (its aka);
-- St. Joseph Catholic School's page is its Place's entry. Left empty, the checks split: Campus Events' website (the
-- menu's /calendar/ is an RSS feed), the Libraries' and St. Joseph Catholic School's Facebook.

update public.town_pages set entry_id = 'csbsju-events', links = '[{"kind": "website", "url": "https://www.csbsju.edu/"}, {"kind": "facebook", "url": "https://www.facebook.com/csbsju"}, {"kind": "instagram", "url": "https://www.instagram.com/csbsju/"}]'::jsonb, about = 'Our two colleges work intentionally to create learning experiences that meet the goals of each student. The result is a supportive, welcoming, coeducational learning environment with opportunities to thrive.' where town = 'st-joseph-mn' and slug = 'csbsju' and not organizer;
update public.town_pages set entry_id = 'csbsju-events', links = '[]'::jsonb, about = about where town = 'st-joseph-mn' and slug = 'csbsju-campus-events' and not organizer;
update public.town_pages set entry_id = 'csbsju-libraries', links = '[{"kind": "website", "url": "https://www.csbsju.edu/libraries/"}, {"kind": "instagram", "url": "https://www.instagram.com/csbsjulibraries/"}]'::jsonb, about = 'The CSB and SJU Libraries serve the combined student body with a joint staff and coordinated programs and services.' where town = 'st-joseph-mn' and slug = 'csbsju-libraries' and not organizer;
update public.town_pages set entry_id = 'csbsju-music', links = '[{"kind": "website", "url": "https://www.csbsju.edu/music/"}, {"kind": "facebook", "url": "https://www.facebook.com/csbsjumusic"}, {"kind": "instagram", "url": "https://www.instagram.com/csbsjumusic/"}]'::jsonb, about = 'The College of Saint Benedict and Saint John''s University Music Department offers opportunities for students across all disciplines to engage with music at all levels, taught by exceptional faculty in world-class facilities.' where town = 'st-joseph-mn' and slug = 'csbsju-music' and not organizer;
update public.town_pages set entry_id = 'csbsju-outdoor-u', links = '[{"kind": "website", "url": "https://www.csbsju.edu/outdooru/"}, {"kind": "facebook", "url": "https://www.facebook.com/saintjohnsoutdooru"}, {"kind": "instagram", "url": "https://www.instagram.com/stjohnsoutdooru/"}]'::jsonb, about = 'Saint John’s Outdoor University provides environmental and outdoor education through classes, events, and initiatives with the Abbey Arboretum, Saint John’s University and the College of Saint Benedict.' where town = 'st-joseph-mn' and slug = 'csbsju-outdoor-u' and not organizer;
update public.town_pages set entry_id = 'sju', links = '[{"kind": "website", "url": "https://www.csbsju.edu/sot/"}, {"kind": "facebook", "url": "https://www.facebook.com/CollegevilleMN"}, {"kind": "instagram", "url": "https://www.instagram.com/collegevillemn/"}]'::jsonb, about = 'Rooted in the Catholic and Benedictine traditions of study, prayer, and communal life, Saint John’s School of Theology and Seminary forms visionary leaders to serve the church and the world.' where town = 'st-joseph-mn' and slug = 'sju-school-of-theology' and not organizer;
update public.town_pages set entry_id = 'st-johns-prep', links = '[{"kind": "website", "url": "https://sjprep.net/"}, {"kind": "facebook", "url": "https://www.facebook.com/SaintJohnsPrepMN"}, {"kind": "instagram", "url": "https://www.instagram.com/saintjohnsprep/"}]'::jsonb, about = 'Saint John’s Prep is a premier arts and sciences world school where we prize imagination, creativity and discovery.' where town = 'st-joseph-mn' and slug = 'st-johns-prep' and not organizer;
update public.town_pages set entry_id = 'st-joseph-catholic-school', links = '[{"kind": "website", "url": "https://ccsprek12.org/elementary/sjcs"}]'::jsonb, about = 'St. Joseph Catholic School is a vibrant school community, where academic excellence, faith formation, and a strong sense of family come together to nurture our students.' where town = 'st-joseph-mn' and slug = 'st-joseph-catholic' and not organizer;

-- 20261206191934's, with the logo of a page whose entry is a Place.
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
    -- A page whose entry is a Place shows that Place's Search logo, as private.entry_picture does (one logo per
    -- place, in one look, wherever it shows; logo-cutouts 06).
    'logo', coalesce(
      (select jsonb_build_object('url', ph.url, 'hue', ph.hue) from public.place_photos ph
        where ph.entry_id = p.entry_id and ph.status = 'live' and ph.kind = 'logo' order by ph.position limit 1),
      (select jsonb_build_object('url', pl.search_logo->>'url',
                                 'hue', case when coalesce((pl.search_logo->>'chroma')::boolean, true)
                                             then (pl.search_logo->>'hue')::numeric end)
         from public.places pl
        where pl.entry_id = p.entry_id and pl.search_logo->>'url' is not null order by pl.name limit 1)),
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
  left join lateral (select ph.url, ph.credit from public.place_photos ph
                     where ph.entry_id = p.entry_id and ph.status = 'live' and ph.kind = 'photo'
                     order by ph.position limit 1) cover on true
  where p.town = p_town and p.slug = p_slug
$$;
