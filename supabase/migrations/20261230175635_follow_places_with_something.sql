-- Onboarding's Follow places shows only a Place or page with something in the app, and a college as one circle
-- (BP app onboarding 79; Jesse, 2026-12-30: "show only places that have events or data in the app", "have the college
-- first and if they follow that then the sub actagories show"). Adds only: one read and one column.

-- Which Places (by registry entry) and which sources (a Town page names one) have an Event or News in the app, coming
-- or past. The caller's own rights answer (security invoker): with the app's public key that is every approved Event
-- that is not for friends or a private Group, and every published News. `upcomingTags`' two filters besides: no seed
-- row, no followers-only Event (CommunityAPI.realOnly).
create function public.follow_items()
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  with items as (
    select place_entry_id, source_name from public.club_events
    where status = 'approved' and kind = 'event' and cancelled_at is null and followers_only is false
      and (submitted_by is not null or source_name is not null)
    union
    select place_entry_id, source_name from public.board_items where status = 'published')
  select jsonb_build_object(
    'entries', coalesce((select jsonb_agg(distinct place_entry_id) from items where place_entry_id is not null), '[]'::jsonb),
    'sources', coalesce((select jsonb_agg(distinct source_name) from items where source_name is not null), '[]'::jsonb))
$$;

revoke execute on function public.follow_items() from public;
grant execute on function public.follow_items() to anon, authenticated;

-- A page that is a part of another page: the college's Music, Libraries and the rest are parts of CSB SJU. Follow
-- places shows the whole alone, and its parts once it is followed.
alter table public.town_pages
  add column part_of uuid references public.town_pages (id) on delete set null;

update public.town_pages p
set part_of = c.id
from public.town_pages c
where c.town = 'st-joseph-mn' and c.slug = 'csbsju' and p.town = c.town
  and p.slug in ('csbsju-campus-events', 'csbsju-libraries', 'csbsju-literary-arts-institute', 'csbsju-music',
                 'csbsju-outdoor-u', 'sju-school-of-theology');
