-- Every upcoming Event's matched photo is judged on that Event (BP app docs/plans/event-photos/issues/38-every-photo-judged-on-its-event.md; Jesse,
-- 2026-12-29, of a Johnnies game on a high school tournament: "is the photo correct"; "How do we have your reasoning go
-- into every single photo that is in the app?").
--
-- 1. public.event_photo_fit: the judges' verdict on one Event with one photo the app matched to it (a scene of its place's
--    kind of Event, or its place's cover). down (two judges agreed) keeps that photo off that Event only.
-- 2. public.photos_to_match: the upcoming Events, games aside, whose matched photo has no verdict, or whose title changed
--    since. public.save_photo_fit: the morning's verdicts.
-- 3. public.event_picture, from supabase/event_picture.sql: skips a photo with a down for that Event.
--
-- Roll back: re-run event_picture from the newest migration before this one that makes it, then
-- drop function public.photos_to_match(int), public.save_photo_fit(jsonb); drop table public.event_photo_fit.

-- 1.
create table public.event_photo_fit (
  event_id uuid not null references public.club_events (id) on delete cascade,
  photo_id bigint not null references public.place_photos (id) on delete cascade,
  title text not null,
  verdict text not null check (verdict in ('run', 'weak', 'down', 'split')),
  why text,
  judged_at timestamptz not null default now(),
  primary key (event_id, photo_id)
);
create index event_photo_fit_photo on public.event_photo_fit (photo_id);
comment on table public.event_photo_fit is
  'The photo judges'' verdict on one Event with one photo the app matched to it (BP app event-photos 38). down: two judges agreed, and event_picture skips it. split: they disagreed, it stays.';
alter table public.event_photo_fit enable row level security;
-- event_picture runs as its caller, so every reader of an Event may read the verdict, never the reason.
create policy "Everyone reads which photos an Event skips" on public.event_photo_fit for select using (true);
revoke all on public.event_photo_fit from public, anon, authenticated;
grant select (event_id, photo_id, verdict) on public.event_photo_fit to anon, authenticated, watch;
grant all on public.event_photo_fit to service_role;

-- 2.
create or replace function public.photos_to_match(p_most int default 60)
returns table (event_id uuid, title text, event_date date, location text, host text, about text,
               photo_id bigint, url text, kind text, shows text, source_url text)
language sql
stable
security definer
set search_path = ''
as $$
  select e.id, e.title, e.event_date, e.location, e.place_entry_id, left(e.description, 800),
         p.id, p.url, p.kind, p.description, p.source_url
    from public.club_events e
    cross join lateral (select public.event_picture(e.id) as pic offset 0) x
    cross join lateral (select q.* from public.place_photos q
                         where q.entry_id = e.place_entry_id and q.status = 'live' and q.url = x.pic->>'url'
                           and q.kind = case when x.pic ? 'scene' then 'scene' else 'photo' end
                         order by q.position, q.id limit 1) p
    left join public.event_photo_fit f on f.event_id = e.id and f.photo_id = p.id
   where e.status = 'approved' and e.cancelled_at is null
     and (e.event_date >= (now() at time zone 'America/Chicago')::date or e.end_at >= now())
     and coalesce(cardinality(e.team_ids), 0) < 2
     and (x.pic ? 'scene' or x.pic ? 'cover')
     and (f.event_id is null or f.title <> e.title)
   order by e.event_date, e.id
   limit p_most
$$;
revoke all on function public.photos_to_match(int) from public, anon, authenticated;
grant execute on function public.photos_to_match(int) to watch, service_role;

create or replace function public.save_photo_fit(p_rows jsonb)
returns int
language sql
security definer
set search_path = ''
as $$
  with saved as (
    insert into public.event_photo_fit (event_id, photo_id, title, verdict, why)
    select r.event_id, r.photo_id, r.title, r.verdict, left(r.why, 200)
      from jsonb_to_recordset(p_rows) as r(event_id uuid, photo_id bigint, title text, verdict text, why text)
      join public.club_events e on e.id = r.event_id
      join public.place_photos p on p.id = r.photo_id and p.kind in ('scene', 'photo')
    on conflict (event_id, photo_id) do update
       set title = excluded.title, verdict = excluded.verdict, why = excluded.why, judged_at = now()
    returning 1)
  select count(*)::int from saved;
$$;
revoke all on function public.save_photo_fit(jsonb) from public, anon, authenticated;
grant execute on function public.save_photo_fit(jsonb) to watch, service_role;

-- 3.
create or replace function public.event_picture(p_event uuid)
returns jsonb
language sql
stable
security invoker
set search_path = public
as $$
  select (x.pic - 'own')
         -- An exhibit's other pieces, after the one leading its card (event-photos 25).
         || case when x.pic->>'own' is not null then coalesce((
                   select jsonb_build_object('pieces', jsonb_agg(jsonb_build_object('url', q.url, 'kind', 'photo',
                                                                 'credit', q.credit, 'site', q.source_url,
                                                                 'w', q.width, 'h', q.height)
                                                               order by q.position, q.id))
                     from (select q.* from public.place_photos q
                            where q.event_id = p_event and q.status = 'live' and q.kind = 'event'
                              and q.id <> (x.pic->>'own')::bigint
                            order by q.position, q.id
                            limit 9) q
                   having count(*) > 0), '{}'::jsonb)
                 else '{}'::jsonb end
         || case when f.url is not null and x.pic->>'url' is distinct from f.url
                 then jsonb_build_object('flyer', jsonb_build_object('url', f.url, 'kind', 'photo', 'credit', f.credit,
                                                                     'site', f.source_url, 'w', f.width, 'h', f.height,
                                                                     'whole', true))
                 else '{}'::jsonb end
         || case when f.url is not null and exists (
                   select 1 from public.place_photos o
                     join public.club_events oe on oe.id = o.event_id
                    where o.url = f.url and o.kind = 'flyer' and o.status = 'live' and o.event_id <> p_event
                      and oe.status = 'approved'
                      and lower(oe.title) <> lower(f.title))
                 then '{"lineup": true}'::jsonb
                 else '{}'::jsonb end
  from (
      select coalesce(
        (select case when p.whole then '{"whole": true}'::jsonb else '{}'::jsonb end
                || jsonb_build_object('own', p.id, 'url', p.url, 'kind', 'photo', 'credit', p.credit, 'site', p.source_url,
                                   'w', p.width, 'h', p.height,
                                   'more', coalesce((select jsonb_agg(jsonb_build_object('url', o.url, 'kind', 'photo',
                                                              'credit', o.credit, 'site', o.source_url,
                                                              'w', o.width, 'h', o.height)
                                                            order by o.position, o.id)
                                                       from public.place_photos o
                                                      where o.entry_id = e.place_entry_id and o.status = 'live'
                                                        and o.kind = 'photo'), '[]'::jsonb))
           from public.club_events e
           join public.place_photos p on p.event_id = e.id and p.status = 'live' and p.kind = 'event'
          where e.id = p_event
          -- The first of its set leads (event-photos 25).
          order by p.position, p.id
          limit 1),
        (select case when s.whole then '{"whole": true}'::jsonb else '{}'::jsonb end
                || jsonb_build_object('scene', true, 'url', s.url, 'kind', 'photo', 'credit', s.credit, 'site', s.source_url,
                                   'w', s.width, 'h', s.height,
                                   'more', coalesce((select jsonb_agg(jsonb_build_object('url', o.url, 'kind', 'photo',
                                                              'credit', o.credit, 'site', o.source_url,
                                                              'w', o.width, 'h', o.height)
                                                            order by o.position, o.id)
                                                       from public.place_photos o
                                                      where o.entry_id = s.entry_id and o.status = 'live'
                                                        and o.kind = 'photo'), '[]'::jsonb))
           from public.club_events e
           -- The Event's subject, season and gender read once, not once per scene photo of its place (up to 25),
           -- and only when its place has a scene: offset 0 keeps Postgres from pasting them back into the
           -- filter (2026-10-31).
           join lateral (select private.event_subject(e.title, e.sport, e.category, e.description, e.location) as subject,
                                private.season_of(e.event_date) as season,
                                coalesce(private.event_gender(e.title, e.sport), '') as gender
                          where exists (select 1 from public.place_photos x
                                         where x.entry_id = e.place_entry_id and x.status = 'live' and x.kind = 'scene')
                          offset 0) k on true
           join public.place_photos s on s.entry_id = e.place_entry_id and s.status = 'live' and s.kind = 'scene'
          where e.id = p_event
            and k.subject = any (s.subjects)
            and (s.seasons = '{}' or k.season = any (s.seasons)
                 or ('christmas' = any (s.seasons) and private.christmas_fit(e.title, e.event_date)))
            and not ('girls' = any (s.subjects) and k.gender = 'boys')
            and not ('boys' = any (s.subjects) and k.gender = 'girls')
            -- Two judges said it shows other people than this Event's (event-photos 38): the next one that fits.
            and not exists (select 1 from public.event_photo_fit n
                             where n.event_id = p_event and n.photo_id = s.id and n.verdict = 'down')
          order by s.seasons = '{}', md5(e.id::text || s.id::text)
          limit 1),
        -- A flyer is always whole.
        (select '{"whole": true}'::jsonb
                || jsonb_build_object('url', f.url, 'kind', 'photo', 'credit', f.credit, 'site', f.source_url,
                                   'w', f.width, 'h', f.height,
                                   'more', coalesce((select jsonb_agg(jsonb_build_object('url', o.url, 'kind', 'photo',
                                                              'credit', o.credit, 'site', o.source_url,
                                                              'w', o.width, 'h', o.height)
                                                            order by o.position, o.id)
                                                       from public.place_photos o
                                                      where o.entry_id = e.place_entry_id and o.status = 'live'
                                                        and o.kind = 'photo'), '[]'::jsonb))
           from public.club_events e
           join public.place_photos f on f.event_id = e.id and f.status = 'live' and f.kind = 'flyer'
          where e.id = p_event),
        -- The place's own picture says so when it is a photo: the Event's Town card goes white, its page keeps it.
        -- A cover brings its place's logo, which a small card shows in its place (town-feed 102), as
        -- private.entry_picture picks it; read here, since the morning's watch role may not run that one.
        -- offset 0 keeps Postgres from pasting place_picture back in, once per use.
        -- A cover two judges sent down for this Event (event-photos 38) leaves only that logo, else nothing.
        (select case when c.picture->>'kind' = 'photo'
                     then (select case when exists (select 1 from public.event_photo_fit n
                                                      join public.place_photos np on np.id = n.photo_id
                                                     where n.event_id = p_event and n.verdict = 'down'
                                                       and np.url = c.picture->>'url')
                                       then j.logo->'logo'
                                       else c.picture || '{"cover": true}'::jsonb || j.logo end
                             from (select coalesce(
                               (select jsonb_build_object('logo', jsonb_build_object('url', l.url, 'kind', 'logo', 'hue', l.hue))
                                  from public.place_photos l
                                 where l.entry_id = c.entry and l.status = 'live' and l.kind = 'logo'
                                 order by l.position limit 1),
                               (select jsonb_build_object('logo', jsonb_build_object('url', pl.search_logo->>'url', 'kind', 'logo',
                                         'hue', case when coalesce((pl.search_logo->>'chroma')::boolean, true)
                                                     then (pl.search_logo->>'hue')::numeric end))
                                  from public.places pl
                                 where pl.entry_id = c.entry and pl.search_logo->>'url' is not null
                                 order by pl.name limit 1),
                               '{}'::jsonb) as logo offset 0) j)
                     else c.picture end
           from (select e.place_entry_id as entry, public.place_picture(e.place_entry_id) as picture
                   from public.club_events e where e.id = p_event offset 0) c))
  -- Pick the picture once (BP app town-feed 80): without offset 0 Postgres pasted the whole pick into each of the
  -- four places below that read it, so every card picked its picture four times.
  offset 0
  ) x(pic)
  left join lateral (select fl.url, fl.credit, fl.source_url, fl.width, fl.height, e.title
                       from public.place_photos fl
                       join public.club_events e on e.id = fl.event_id
                      where fl.event_id = p_event and fl.status = 'live' and fl.kind = 'flyer'
                      limit 1) f on true
$$;
