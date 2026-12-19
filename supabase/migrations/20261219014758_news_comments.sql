-- Comments on News (BP app news 03; Jesse's yes to the three picks and to this change at Ship, 2026-12-14). A News
-- takes comments as a neighbour's post does, in the same table, so the check, Report and blocks stay one copy:
--
--   1. public.event_comments   a comment is on a post (event_id) or on a News (news_id), never both. Adds only.
--   2. "read comments"         a News's shown comments are read by everyone who may see the News (published), as a
--                              post's are; a blocked writer stays hidden both ways.
--   3. "own comments insert"   your own, pending, on a published News too. Deleting: only your own (a News has nobody
--                              who posted it; Review takes one down through Report).
--   4. comment_at_names        a News's thread is everyone with a shown comment on it.
--   5. claim_comment           the check claims a News comment as a post's. From 20261122001550_comment_claim_limit.sql.
--   6. get_post_comments,      a News's comments and the pill's count, read by the News's id.
--      comment_count
--   7. report_comment          a News comment can be reported; its words go to Review with the News's headline.
--   8. get_my_comment_notices  the bell: an @ of you in a comment on a News, "replied to you", as a row the app opens
--                              as that News. A News has no poster, so no "commented" row. Its return type gains the
--                              News's columns (source_name, source_url, description, place_picture), so it is dropped
--                              first. From 20261212183644_bell_names_the_page.sql.
--   9. comment_readers,        the push for an @ of you on a News, "replied to you", which opens the bell. From
--      alert_comment           20261212215115_comment_push_reaches_runner.sql.
--
-- The Town feed's News row carries the pill's count (`comments` in poster): 20261219014800_news_small_big.sql's copy (remade 2026-12-18 in place of 20261214162921, never applied).
-- Live on 2026-12-14: no News has comments; posts' comments are untouched.
--
-- Roll back: re-run each function from the file named beside it and the two rules from 20261121051250_comments_work.sql,
-- after deleting the News comments; news_id can stay.

-- 1.
alter table public.event_comments
  alter column event_id drop not null,
  add column news_id uuid references public.board_items (id) on delete cascade,
  add constraint event_comments_one_subject check ((event_id is null) <> (news_id is null));
create index event_comments_news_idx on public.event_comments (news_id, created_at) where news_id is not null;

-- 2.
alter policy "read comments" on public.event_comments
  using (event_comments.user_id = (select auth.uid())
         or (event_comments.status = 'shown' and private.shows_poster(event_comments.user_id)
             and (exists (select 1 from public.club_events e
                          where e.id = event_comments.event_id and e.kind = 'post'
                            and private.shows_poster(e.submitted_by))
                  or exists (select 1 from public.board_items b
                             where b.id = event_comments.news_id and b.status = 'published'))));

-- 3.
alter policy "own comments insert" on public.event_comments
  with check (event_comments.user_id = (select auth.uid()) and event_comments.status = 'pending'
              and event_comments.checked_at is null
              and (exists (select 1 from public.club_events e
                           where e.id = event_comments.event_id and e.kind = 'post' and e.status = 'approved'
                             and private.shows_poster(e.submitted_by))
                   or exists (select 1 from public.board_items b
                              where b.id = event_comments.news_id and b.status = 'published'
                                and b.category in ('business', 'announcement', 'campus', 'school', 'road'))));

-- 4. As 20261121051250_comments_work.sql's, but for the thread: a post's or a News's.
create or replace function private.comment_at_names(p_user uuid, p_post uuid, p_body text, p_names jsonb)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with a as (
    select x.v, x.n, x.v->>'kind' as kind, lower(x.v->>'id') as id, x.v->>'name' as name
    from jsonb_array_elements(case when jsonb_typeof(p_names) = 'array' then p_names else '[]'::jsonb end)
         with ordinality x(v, n)
    where jsonb_typeof(x.v) = 'object' and char_length(btrim(coalesce(x.v->>'name', ''))) > 0
      and strpos(coalesce(p_body, ''), '@' || (x.v->>'name')) > 0
  ),
  thread as (
    select e.submitted_by as id from public.club_events e where e.id = p_post
    union
    select c.user_id from public.event_comments c
    where (c.event_id = p_post or c.news_id = p_post) and c.status = 'shown'
  ),
  kept as (
    select 'user' as kind, t.user_id::text as id, a.n,
           jsonb_build_object('kind', 'user', 'id', t.user_id, 'name', a.name) as v
    from a
    join public.town_profiles t on t.user_id::text = a.id
    join auth.users u on u.id = t.user_id
    where a.kind = 'user' and strpos(coalesce(t.display_name, ''), a.name) > 0
      and t.user_id <> p_user and not coalesce(u.is_anonymous, false)
      and not private.blocked_between(p_user, t.user_id)
      and (exists (select 1 from thread th where th.id = t.user_id)
           or exists (select 1 from private.friendships f
                      where f.a = least(p_user, t.user_id) and f.b = greatest(p_user, t.user_id)))
    union all
    select 'place', pl.id::text, a.n, jsonb_build_object('kind', 'place', 'id', pl.id, 'name', a.name)
    from a
    join public.places pl on pl.id::text = a.id
    where a.kind = 'place' and pl.closed_at is null and strpos(pl.name, a.name) > 0
  )
  select jsonb_agg(k.v order by k.n)
  from (select distinct on (kind, id) v, n from kept order by kind, id, n) k
$$;
revoke execute on function private.comment_at_names(uuid, uuid, text, jsonb) from public, anon, authenticated;

-- 5. As 20261122001550_comment_claim_limit.sql's, but a published News is a live subject too.
create or replace function public.claim_comment(p_comment uuid, p_user uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_claimed boolean;
begin
  perform pg_advisory_xact_lock(hashtextextended('claim_comment:' || p_user::text, 0));
  if (select count(*) from private.comment_checks
      where user_id = p_user and at > now() - interval '24 hours') >= 50 then
    return 'limit';
  end if;
  with c as (
    update public.event_comments c
    set checked_at = now(),
        created_at = now(),
        at_names = private.comment_at_names(p_user, coalesce(c.event_id, c.news_id), c.body, c.at_names)
    where c.id = p_comment and c.user_id = p_user and c.status = 'pending' and c.checked_at is null
      and (exists (select 1 from public.club_events e
                   where e.id = c.event_id and e.kind = 'post' and e.status = 'approved'
                     and not private.blocked_between(p_user, e.submitted_by)
                     and (not e.friends_only or e.submitted_by = p_user
                          or exists (select 1 from private.friendships f
                                     where f.a = least(p_user, e.submitted_by) and f.b = greatest(p_user, e.submitted_by))))
           or exists (select 1 from public.board_items b where b.id = c.news_id and b.status = 'published'))
    returning 1
  )
  select exists (select 1 from c) into v_claimed;
  if not v_claimed then
    return 'no';
  end if;
  insert into private.comment_checks (user_id) values (p_user);
  return 'claimed';
end
$$;
revoke execute on function public.claim_comment(uuid, uuid) from public, anon, authenticated;
grant execute on function public.claim_comment(uuid, uuid) to service_role;

-- 6. A post's or a News's comments, by its id; on a News only the writer deletes.
create or replace function public.get_post_comments(p_post uuid)
returns table (id uuid, body text, created_at timestamptz, author jsonb, at_names jsonb, mine boolean, can_delete boolean)
language sql
stable
security invoker
set search_path = ''
as $$
  select c.id, c.body, c.created_at,
         private.post_poster(c.user_id, null) - 'tagged',
         private.post_at_names(c.at_names),
         c.user_id = auth.uid(),
         c.user_id = auth.uid() or coalesce(e.submitted_by = auth.uid(), false)
  from public.event_comments c
  left join public.club_events e on e.id = c.event_id
  where (c.event_id = p_post or c.news_id = p_post) and c.status = 'shown'
  order by c.created_at, c.id
$$;

create or replace function private.comment_count(p_post uuid)
returns int
language sql
stable
security invoker
set search_path = ''
as $$
  select count(*)::int from public.event_comments c
  where (c.event_id = p_post or c.news_id = p_post) and c.status = 'shown'
$$;

-- 7. As 20261121051250_comments_work.sql's, but a comment on a published News can be reported too.
create or replace function public.report_comment(p_comment uuid, p_reason text)
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := private.need_real();
  v public.event_comments;
  v_words text;
begin
  select c.* into v from public.event_comments c
  left join public.club_events e on e.id = c.event_id
  left join public.board_items b on b.id = c.news_id
  where c.id = p_comment and c.user_id <> me and c.status = 'shown' and private.shows_poster(c.user_id)
    and ((e.status = 'approved' and private.shows_poster(e.submitted_by)
          and (not e.friends_only or private.sees_post(e.submitted_by)))
         or b.status = 'published');
  if v.id is null then
    raise exception 'comment_not_seen' using errcode = '42501';
  end if;
  v_words := coalesce((select e.title from public.club_events e where e.id = v.event_id),
                      (select b.title from public.board_items b where b.id = v.news_id));
  insert into private.comment_reports (comment_id, writer_name, body, post_words, reason)
  select v.id, (select btrim(p.display_name) from public.town_profiles p where p.user_id = v.user_id),
         v.body, v_words, p_reason;
end;
$$;

-- 8. As 20261212183644_bell_names_the_page.sql's, with a News's "replied" rows after the posts' and its columns.
drop function public.get_my_comment_notices();
create function public.get_my_comment_notices()
returns table (
  id uuid,
  title text,
  location text,
  image_url text,
  created_at timestamptz,
  leaves_at timestamptz,
  heart_count int,
  hearted boolean,
  kind text,
  poster jsonb,
  how text,
  who jsonb,
  others int,
  at timestamptz,
  -- A News's (news 03): its place, its post, its short line and its place's picture.
  source_name text,
  source_url text,
  description text,
  place_picture jsonb
)
language sql
stable
security invoker
set search_path = ''
as $$
  with mine as (
    select c.event_id, case when case when e.as_place is null and e.as_page is null then e.submitted_by = auth.uid()
                       else private.runs_as(auth.uid(), e.as_place, e.as_page) end then 'commented' else 'replied' end as how,
           c.user_id, c.created_at
    from public.event_comments c
    join public.club_events e on e.id = c.event_id
    where c.status = 'shown' and c.user_id <> auth.uid() and c.created_at > now() - interval '7 days'
      and (case when e.as_place is null and e.as_page is null then e.submitted_by = auth.uid()
                else private.runs_as(auth.uid(), e.as_place, e.as_page) end
           or coalesce(c.at_names, '[]'::jsonb) @> jsonb_build_array(jsonb_build_object('kind', 'user', 'id', auth.uid())))
      and not exists (select 1 from public.feed_mutes m
                      where m.user_id = auth.uid() and m.host in (c.user_id::text, coalesce(e.as_place, e.as_page::text, e.submitted_by::text)))
      and not exists (select 1 from private.my_not_interested() n where n.item_id = e.id)
  ),
  rows as (
    select m.event_id, m.how, max(m.created_at) as at, count(distinct m.user_id)::int - 1 as others,
           (array_agg(m.user_id order by m.created_at desc))[1] as newest
    from mine m
    group by 1, 2
  ),
  -- An @ of you in a comment on a News (news 03): not from someone you muted, nor on a News whose place you muted or
  -- you said Not interested to.
  news_mine as (
    select c.news_id, c.user_id, c.created_at
    from public.event_comments c
    join public.board_items b on b.id = c.news_id
    where c.status = 'shown' and c.user_id <> auth.uid() and c.created_at > now() - interval '7 days'
      and coalesce(c.at_names, '[]'::jsonb) @> jsonb_build_array(jsonb_build_object('kind', 'user', 'id', auth.uid()))
      and not exists (select 1 from public.feed_mutes m
                      where m.user_id = auth.uid() and m.host in (c.user_id::text, b.source_name))
      and not exists (select 1 from public.news_hides h where h.user_id = auth.uid() and h.item_id = c.news_id)
  ),
  news_rows as (
    select m.news_id, max(m.created_at) as at, count(distinct m.user_id)::int - 1 as others,
           (array_agg(m.user_id order by m.created_at desc))[1] as newest
    from news_mine m
    group by 1
  )
  select x.* from (
    select e.id, e.title, e.location, e.image_url, e.created_at, e.created_at + interval '7 days',
           private.heart_count(e.id),
           exists (select 1 from public.event_likes h where h.event_id = e.id and h.user_id = auth.uid()),
           'post'::text,
           pp.poster || jsonb_strip_nulls(jsonb_build_object('aspect', e.image_aspect, 'more_photos', e.more_photos,
                                                             'friends_only', e.friends_only,
                                                             'at_names', private.post_at_names(e.at_names),
                                                             'comments', private.comment_count(e.id))),
           r.how,
           private.post_poster(r.newest, null) - 'tagged',
           r.others,
           r.at,
           null::text, null::text, null::text, null::jsonb
    from rows r
    join public.club_events e on e.id = r.event_id
    cross join lateral (select private.post_poster(e.submitted_by, e.tagged, e.as_place, e.as_page) as poster) pp
    where pp.poster is not null
    union all
    -- A News as the Town feed sends it (private.news_cards): gone from the bell once it leaves the feed.
    select n.id, n.title, null::text, n.image_url, n.shows_at, n.leaves_at, n.heart_count, n.hearted, 'news'::text,
           coalesce(n.poster, '{}'::jsonb) || jsonb_build_object('comments', private.comment_count(n.id)),
           'replied'::text,
           private.post_poster(r.newest, null) - 'tagged',
           r.others,
           r.at,
           n.source_name, n.source_url, n.blurb, n.place_picture
    from news_rows r
    cross join lateral private.news_cards(array[r.news_id], now()) n
  ) x
  order by x.at desc
  limit 30
$$;
revoke execute on function public.get_my_comment_notices() from public, anon;
grant execute on function public.get_my_comment_notices() to authenticated;

-- 9. As 20261212215115_comment_push_reaches_runner.sql's, but someone a comment on a published News names reaches its
-- push, unless they muted the writer or the News's place, or said Not interested to it.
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
  left join public.club_events e on e.id = c.event_id
  left join public.board_items b on b.id = c.news_id
  where r is not null and r <> c.user_id
    and not private.blocked_between(r, c.user_id)
    and ((e.kind = 'post' and e.status = 'approved'
          and not private.blocked_between(r, e.submitted_by)
          and (not e.friends_only or r = e.submitted_by
               or exists (select 1 from private.friendships f
                          where f.a = least(r, e.submitted_by) and f.b = greatest(r, e.submitted_by)))
          and (e.club_id is null or r = e.submitted_by
               or exists (select 1 from public.clubs g where g.id = e.club_id and g.status = 'approved' and not g.private)
               or exists (select 1 from public.club_members j where j.club_id = e.club_id and j.user_id = r))
          and not exists (select 1 from public.feed_mutes m
                          where m.user_id = r and m.host in (c.user_id::text, coalesce(e.as_place, e.as_page::text, e.submitted_by::text)))
          and not exists (select 1 from public.feed_actions a
                          where a.user_id = r and a.item_id = e.id and a.action in ('not_interested', 'reported')))
         or (b.status = 'published'
             and not exists (select 1 from public.feed_mutes m
                             where m.user_id = r and m.host in (c.user_id::text, b.source_name))
             and not exists (select 1 from public.news_hides h where h.user_id = r and h.item_id = b.id)))
$$;

-- The post's own push goes to nobody on a News (no poster); its thread is the News's.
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
                       p_thread := coalesce(new.event_id, new.news_id)::text);
  return null;
exception when others then
  raise warning 'alert_comment: %', sqlerrm;
  return null;
end;
$$;
