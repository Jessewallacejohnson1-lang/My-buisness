-- "Your Event drew N" (BP app docs/plans/business-accounts, ticket 28). Adds one read; changes nothing else.
--
--   my_event_crowds()  The caller's own Events (every Place or Organizer page they run) that ended in the bell's last
--                      7 days with 10 Going or more, each with its final Going count, as its card counts it
--                      (`private.card_going`: neighbours only), and whether it beat every earlier Event in the town
--                      ('town') or the page's own ('place'). The hello pill says each once; the bell keeps it 7 days.
--
-- Over: its end_at, else the end of its Town day. A record beats every other Event that was over by the time it was,
-- strictly; the first Event with Going, in the town or on a page, is no record. An Event on two pages one owner runs
-- comes once.
--
-- ponytail: one town, every shown Event counted; a town column joins the comparison once a second town opens.
--
-- Roll back: drop function public.my_event_crowds().

create or replace function public.my_event_crowds()
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with mine as (
    select c.kind, c.target from public.place_claims c where c.user_id = auth.uid() and c.state = 'linked'
  ),
  pages as (
    select m.kind, m.target, p.name, null::text as source
    from mine m join public.places p on m.kind = 'place' and p.entry_id = m.target
    union all
    select m.kind, m.target, g.name, g.source_name
    from mine m join public.town_pages g on m.kind = 'page' and g.id::text = m.target and g.organizer
  ),
  -- Every shown Event that is over, with its final Going.
  over as (
    select e.id, e.title, e.what, e.image_url, e.place_entry_id, e.as_place, e.as_page, e.source_name,
           coalesce(e.end_at, ((e.event_date + 1)::timestamp at time zone 'America/Chicago')) as ended,
           count(*)::int as n
    from public.club_events e
    join public.event_rsvps r on r.event_id = e.id
    join private.neighbours u on u.id = r.user_id
    where e.status = 'approved' and e.kind = 'event' and e.cancelled_at is null
      and coalesce(e.end_at, ((e.event_date + 1)::timestamp at time zone 'America/Chicago')) <= now()
    group by e.id
  ),
  -- Each page's Events, matched as insights() matches them.
  own as (
    select p.kind, p.target, p.name, o.*
    from pages p
    join over o on case when p.kind = 'place' then o.place_entry_id = p.target or o.as_place = p.target
                        else o.as_page::text = p.target or lower(o.source_name) = lower(p.source) end
  ),
  recent as (
    select distinct on (x.id) * from own x where x.ended > now() - interval '7 days' and x.n >= 10
  )
  select coalesce(jsonb_agg(jsonb_build_object(
           'event_id', x.id,
           'title', x.title,
           'what', x.what,
           'going', x.n,
           'ended', x.ended,
           'kind', x.kind,
           'target', x.target,
           'name', x.name,
           'image', coalesce(x.image_url, public.event_picture(x.id) ->> 'url'),
           'photo', x.image_url is not null or public.event_picture(x.id) ->> 'kind' = 'photo',
           'record', case
             when exists (select 1 from over o where o.id <> x.id and o.ended <= x.ended)
              and not exists (select 1 from over o where o.id <> x.id and o.ended <= x.ended and o.n >= x.n) then 'town'
             when exists (select 1 from own o where o.target = x.target and o.id <> x.id and o.ended <= x.ended)
              and not exists (select 1 from own o where o.target = x.target and o.id <> x.id and o.ended <= x.ended
                                                    and o.n >= x.n) then 'place'
           end) order by x.ended), '[]'::jsonb)
  from recent x
$$;

revoke execute on function public.my_event_crowds() from public, anon;
grant execute on function public.my_event_crowds() to authenticated;
