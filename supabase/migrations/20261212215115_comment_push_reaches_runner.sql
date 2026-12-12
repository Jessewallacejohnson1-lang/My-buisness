-- A comment's push on a post made as a Place or Organizer page reaches whoever runs it now, as the bell does since
-- 20261212183644_bell_names_the_page.sql (BP app docs/plans/business-accounts, ticket 23; Jesse's yes, 2026-12-12), and
-- a mute on the Place or page stops it. Both functions are 20261207211804_launch_alerts.sql's, changed only in the
-- lines marked here: who the post's "commented" goes to, and the mute. Roll back: re-run those two from that file.

create or replace function private.comment_readers(p_comment uuid, p_people uuid[])
returns uuid[]
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(array_agg(distinct r), '{}')
  from unnest(p_people) r
  join public.event_comments c on c.id = p_comment
  join public.club_events e on e.id = c.event_id
  where r is not null and r <> c.user_id
    and e.kind = 'post' and e.status = 'approved'
    and not private.blocked_between(r, c.user_id) and not private.blocked_between(r, e.submitted_by)
    and (not e.friends_only or r = e.submitted_by
         or exists (select 1 from private.friendships f
                    where f.a = least(r, e.submitted_by) and f.b = greatest(r, e.submitted_by)))
    and (e.club_id is null or r = e.submitted_by
         or exists (select 1 from public.clubs g where g.id = e.club_id and g.status = 'approved' and not g.private)
         or exists (select 1 from public.club_members j where j.club_id = e.club_id and j.user_id = r))
    and not exists (select 1 from public.feed_mutes m
                    where m.user_id = r and m.host in (c.user_id::text, coalesce(e.as_place, e.as_page::text, e.submitted_by::text)))
    and not exists (select 1 from public.feed_actions a
                    where a.user_id = r and a.item_id = e.id and a.action in ('not_interested', 'reported'))
$$;

create or replace function private.alert_comment()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poster uuid[];  -- business-accounts 23: whoever runs the Place or page now, for a post as one
  v_name text;
begin
  v_poster := (select case when e.as_place is null and e.as_page is null then array[e.submitted_by]
                           else array(select pc.user_id from public.place_claims pc
                                      where pc.state = 'linked'
                                        and ((pc.kind = 'place' and pc.target = e.as_place)
                                             or (pc.kind = 'page' and pc.target = e.as_page::text))) end
               from public.club_events e where e.id = new.event_id);
  v_name := (select btrim(p.display_name) from public.town_profiles p where p.user_id = new.user_id);
  perform private.push(private.comment_readers(new.id, v_poster), 'comment', null,
                       v_name || ' commented: "' || new.body || '"', p_post := new.event_id,
                       p_thread := new.event_id::text);
  perform private.push(private.comment_readers(new.id, array(
                         select u.id from jsonb_array_elements(coalesce(new.at_names, '[]')) x
                         join auth.users u on u.id::text = x->>'id'
                         where x->>'kind' = 'user' and not (u.id = any (coalesce(v_poster, '{}'))))),
                       'comment', null, v_name || ' replied to you: "' || new.body || '"', p_post := new.event_id,
                       p_thread := new.event_id::text);
  return null;
exception when others then
  raise warning 'alert_comment: %', sqlerrm;
  return null;
end;
$$;
