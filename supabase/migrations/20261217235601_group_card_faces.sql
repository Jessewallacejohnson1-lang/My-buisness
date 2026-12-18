-- Faces on the Groups tab's cards (BP app docs/plans/friends/issues/17-group-card-faces.md; Jesse's yes by name to
-- this live change, 2026-12-15: "I say yes to all database changes"). get_groups also returns faces: up to 3 members,
-- friends first, then the newest in, each {"user_id", "display_name", "avatar_url", "friend"}. Signed out, or a
-- private Group seen from outside, it is empty; the card then says the count alone.
-- get_groups from 20261216180602_group_round_2.sql (the live definition matched it on 2026-12-17). Dropped first: its
-- columns change.
drop function public.get_groups();
create function public.get_groups()
returns table (
  id uuid,
  name text,
  kind text,
  schedule text,
  location text,
  about text,
  page_url text,
  photos jsonb,
  logo jsonb,
  meetings jsonb,
  member_count int,
  joined boolean,
  status text,
  invited_by text,
  image_url text,
  private boolean,
  asked boolean,
  requests int,
  events_by text,
  always_private boolean,
  kind2 text,
  created timestamptz,
  faces jsonb
)
language sql
stable
security definer
set search_path = ''
as $$
  select g.id, g.name, g.kind,
         case when g.open then g.schedule end, case when g.open then g.location end,
         g.description, g.page_url, g.photos, g.logo,
         case when g.open then g.meetings else '[]'::jsonb end,
         g.member_count, g.joined, g.status, g.invited_by, g.image_url, g.private, g.asked, g.requests, g.events_by,
         g.always_private, g.kind2, g.created, g.faces
  from (
    select c.id, c.name, c.kind, c.schedule, c.location, c.description, c.page_url, c.private,
           not c.private or private.inside_group(c.id) as open,
           coalesce(
             (select jsonb_agg(jsonb_build_object('url', p.url, 'kind', 'photo', 'credit', p.credit,
                                                  'site', p.source_url) order by p.position)
                from public.place_photos p
               where p.entry_id = c.entry_id and p.status = 'live' and p.kind = 'photo'),
             case when place.pic->>'kind' = 'photo' then jsonb_build_array(place.pic) end,
             case when c.image_url is not null then jsonb_build_array(jsonb_build_object('url', c.image_url, 'kind', 'photo')) end,
             '[]'::jsonb) as photos,
           coalesce(
             (select jsonb_build_object('url', p.url, 'kind', 'logo', 'hue', p.hue)
                from public.place_photos p
               where p.entry_id = c.entry_id and p.status = 'live' and p.kind = 'logo'
               order by p.position limit 1),
             case when place.pic->>'kind' = 'logo' then place.pic end) as logo,
           private.coming_up(case when c.calendar is null then public.group_meetings(c.meets, today.d, 10)
                                  else c.calendar end, now()) as meetings,
           private.member_count(c.id) as member_count,
           auth.uid() is not null
             and exists (select 1 from public.club_members m where m.club_id = c.id and m.user_id = auth.uid())
             as joined,
           c.status,
           case when c.status <> 'rejected' then private.invited_by(c.id) end as invited_by,
           c.image_url,
           exists (select 1 from private.club_requests q where q.club_id = c.id and q.user_id = auth.uid()
                   and q.answer is distinct from 'yes') as asked,
           case when c.submitted_by = auth.uid() then
             (select count(*)::int from private.club_requests q
               where q.club_id = c.id and q.answer is null and private.findable(q.user_id)) end as requests,
           c.events_by,
           coalesce(c.submitted_by = auth.uid() and private.group_held(c.id), false) as always_private,
           c.kind2,
           case when c.submitted_by is not null then c.created_at end as created,
           -- Up to 3 members for the card, friends first, then the newest in: to a real account only, and for a
           -- private Group only to those inside it. Each is findable (never the caller, nobody blocked either way).
           case when auth.uid() is not null and public.is_real_account()
                     and (not c.private or private.inside_group(c.id)) then
             coalesce((select jsonb_agg(jsonb_build_object('user_id', r.user_id, 'display_name', r.display_name,
                                                           'avatar_url', r.avatar_url, 'friend', w.friend)
                                        order by w.friend desc, w.at desc)
                         from (select m.user_id, m.created_at as at,
                                      private.relation(auth.uid(), m.user_id) = 'friends' as friend
                                 from public.club_members m
                                where m.club_id = c.id and private.findable(m.user_id)
                                order by 3 desc, m.created_at desc, m.user_id
                                limit 3) w
                         cross join lateral private.neighbor_row(auth.uid(), w.user_id) r), '[]'::jsonb)
             else '[]'::jsonb end as faces
    from public.clubs c
    cross join (select (now() at time zone 'America/Chicago')::date as d) today
    left join lateral (select public.place_picture(c.place_entry_id) as pic) place on true
    where c.status <> 'closed'
      and (c.status = 'approved'
       or (auth.uid() is not null
           and (c.submitted_by = auth.uid() or (c.status = 'pending' and private.sees_group(c.id)))))
  ) g
  order by g.member_count desc, (g.photos <> '[]'::jsonb) desc, (g.logo is not null) desc, g.name
$$;
grant execute on function public.get_groups() to anon, authenticated;
