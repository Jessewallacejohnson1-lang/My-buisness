-- Insights leftovers (BP app docs/plans/business-accounts, ticket 20). Everything else is
-- 20261209041132_insights_top_items.sql's.
--
--   insights(...)          The audience also counts followers' views by weekday (active_days, Sunday first), so the
--                          active times headline names the busiest days. Each Event's and News story's numbers come
--                          from one grouped pass over the views, hearts and opens, not a count per item.
--   insights_reach(...)    Only the people reached in the last 30 days, the one number the strip on your own Place or
--                          Organizer page shows, without the whole read.
--
-- Roll back: 20261209041132_insights_top_items.sql's function; drop function public.insights_reach(text, uuid).

create or replace function public.insights(p_place text default null, p_page uuid default null, p_days int default 30)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_source text;
  v_target uuid;
  v_end timestamptz := (date_trunc('day', now() at time zone 'America/Chicago')) at time zone 'America/Chicago';
  v_start timestamptz;
  v_prev timestamptz;
  v_counted timestamptz := timestamptz '2026-12-06 00:00 America/Chicago';
  v_followers int;
  v_out jsonb;
begin
  if p_days not in (7, 30, 90) or (p_place is null) = (p_page is null) then
    raise exception 'insights_bad_ask';
  end if;
  if p_place is not null then
    select p.id into v_target from public.places p where p.entry_id = p_place;
  else
    select g.id, g.source_name into v_target, v_source from public.town_pages g where g.id = p_page and g.organizer;
  end if;
  if v_target is null then
    raise exception 'insights_no_page';
  end if;
  if not private.runs_as(auth.uid(), p_place, p_page) or auth.uid() is null then
    raise exception 'insights_not_yours';
  end if;

  -- Whole Town days back, by the calendar: a span across the fall's clock change is still p_days days.
  v_start := (((v_end at time zone 'America/Chicago')::date - p_days)::timestamp) at time zone 'America/Chicago';
  v_prev := (((v_end at time zone 'America/Chicago')::date - 2 * p_days)::timestamp) at time zone 'America/Chicago';
  select count(*) into v_followers from public.town_follows f
  where f.target_type = case when p_place is not null then 'place' else 'page' end and f.target_id = v_target;

  with items as (
    select e.id, 'event'::text as kind, e.title, e.event_date as day, e.start_time as time, e.image_url as image
    from public.club_events e
    where e.status = 'approved'
      and (case when p_place is not null then e.place_entry_id = p_place or e.as_place = p_place
                else e.as_page = p_page or lower(e.source_name) = lower(v_source) end)
    union all
    select b.id, 'news', b.title, coalesce(b.starts_at, b.published_at, b.created_at)::date, null, b.image_url
    from public.board_items b
    where b.status in ('published', 'archived')
      and (case when p_place is not null then b.place_entry_id = p_place
                else lower(b.source_name) = lower(v_source) end)
  ),
  views as (
    select a.item_id as iid, a.user_id, a.at from public.feed_actions a
    where a.action = 'view' and a.item_id in (select id from items)
    union all
    select v.item_id, v.user_id, v.at from public.news_views v where v.item_id in (select id from items)
    union all
    select s.target_id, s.user_id, s.at from public.insight_actions s
    where s.action = 'seen' and s.target_id in (select id from items)
  ),
  inter as (
    select l.event_id as iid, 'heart'::text as k, l.user_id, l.created_at as at from public.event_likes l
    where l.event_id in (select id from items)
    union all
    select l.item_id, 'heart', l.user_id, l.created_at from public.news_likes l where l.item_id in (select id from items)
    union all
    select c.event_id, 'comment', c.user_id, c.created_at from public.event_comments c
    where c.event_id in (select id from items) and c.status is distinct from 'rejected'
    union all
    select r.event_id, 'going', r.user_id, r.created_at from public.event_rsvps r where r.event_id in (select id from items)
    union all
    select a.item_id, 'share', a.user_id, a.at from public.feed_actions a
    where a.action = 'share' and a.item_id in (select id from items)
  ),
  opens as (
    select a.item_id as iid, a.at from public.feed_actions a where a.action = 'open' and a.item_id in (select id from items)
    union all
    select a.item_id, a.at from public.news_actions a where a.action = 'open' and a.item_id in (select id from items)
  ),
  page as (
    select s.action, s.at from public.insight_actions s
    where s.target_id = v_target and s.target_type = case when p_place is not null then 'place' else 'page' end
  ),
  -- follow_log starts 2026-12-06 (ticket 10); a follow from before it is its town_follows row (an unfollow then left none).
  follows as (
    select l.followed, l.at from public.follow_log l where l.target_id = v_target
    union all
    select true, f.created_at from public.town_follows f
    where f.target_id = v_target and f.created_at < v_counted
      and f.target_type = case when p_place is not null then 'place' else 'page' end
  ),
  -- Each item's numbers in one pass a table, not one count per item (ticket 20).
  vstat as (
    select v.iid, count(*) filter (where v.at >= v_start and v.at < v_end) as views, count(*) as views_all,
           count(distinct v.user_id) as people_all
    from views v group by v.iid
  ),
  xstat as (
    select x.iid, count(*) filter (where x.k = 'heart') as hearts, count(*) filter (where x.k = 'comment') as comments,
           count(*) filter (where x.k = 'share') as shares, count(*) filter (where x.k = 'going') as going,
           bool_or(x.at >= v_start and x.at < v_end) as touched
    from inter x group by x.iid
  ),
  ostat as (
    select o.iid, count(*) as opens from opens o group by o.iid
  ),
  periods as (
    select w, a, b from (values ('now', v_start, v_end), ('before', v_prev, v_start)) x(w, a, b)
  ),
  totals as (
    select q.w, jsonb_build_object(
      'views', (select count(*) from views v where v.at >= q.a and v.at < q.b),
      'people', (select count(distinct v.user_id) from views v where v.at >= q.a and v.at < q.b),
      'event_views', (select count(*) from views v join items i on i.id = v.iid
                      where i.kind = 'event' and v.at >= q.a and v.at < q.b),
      'news_views', (select count(*) from views v join items i on i.id = v.iid
                     where i.kind = 'news' and v.at >= q.a and v.at < q.b),
      'interactions', (select count(*) from inter x where x.at >= q.a and x.at < q.b),
      'engaged', (select count(distinct x.user_id) from inter x where x.at >= q.a and x.at < q.b),
      'hearts', (select count(*) from inter x where x.k = 'heart' and x.at >= q.a and x.at < q.b),
      'comments', (select count(*) from inter x where x.k = 'comment' and x.at >= q.a and x.at < q.b),
      'shares', (select count(*) from inter x where x.k = 'share' and x.at >= q.a and x.at < q.b),
      'going', (select count(*) from inter x where x.k = 'going' and x.at >= q.a and x.at < q.b),
      'net_followers', (select count(*) filter (where f.followed) - count(*) filter (where not f.followed)
                        from follows f where f.at >= q.a and f.at < q.b),
      'page_visits', (select count(*) from page s where s.action = 'open' and s.at >= q.a and s.at < q.b),
      'link_taps', (select count(*) from page s
                    where s.action in ('website', 'facebook', 'instagram', 'phone') and s.at >= q.a and s.at < q.b),
      'directions', (select count(*) from page s where s.action = 'directions' and s.at >= q.a and s.at < q.b)) as n
    from periods q
  ),
  days as (
    select d::date as d, d as a, d + interval '1 day' as b
    from generate_series(v_start at time zone 'America/Chicago', v_end at time zone 'America/Chicago' - interval '1 day',
                         interval '1 day') d
  )
  select jsonb_build_object(
    'days', p_days,
    'start', (v_start at time zone 'America/Chicago')::date,
    'end', (v_end at time zone 'America/Chicago')::date - 1,
    'now', (select n from totals where w = 'now'),
    'before', case when v_prev >= v_counted then (select n from totals where w = 'before') end,
    'by_day', (select jsonb_agg(jsonb_build_object(
                 'day', y.d,
                 'views', (select count(*) from views v where v.at >= y.a at time zone 'America/Chicago'
                                                          and v.at < y.b at time zone 'America/Chicago'),
                 'people', (select count(distinct v.user_id) from views v
                            where v.at >= y.a at time zone 'America/Chicago' and v.at < y.b at time zone 'America/Chicago'),
                 'interactions', (select count(*) from inter x where x.at >= y.a at time zone 'America/Chicago'
                                                                 and x.at < y.b at time zone 'America/Chicago'),
                 'page_visits', (select count(*) from page s where s.action = 'open'
                                   and s.at >= y.a at time zone 'America/Chicago' and s.at < y.b at time zone 'America/Chicago'))
                 order by y.d) from days y),
    'before_by_day', case when v_prev >= v_counted then
               (select jsonb_agg((select count(*) from views v
                                  where v.at >= (y.a - make_interval(days => p_days)) at time zone 'America/Chicago'
                                    and v.at < (y.b - make_interval(days => p_days)) at time zone 'America/Chicago')
                                 order by y.d) from days y) end,
    'items', coalesce((select jsonb_agg(r order by r.views desc, r.day desc) from (
               -- The picture its card shows (an Event's own, else what event_picture falls back to).
               select i.id, i.kind, i.title, i.day, i.time,
                 coalesce(i.image, case when i.kind = 'event' then public.event_picture(i.id) ->> 'url' end) as image,
                 coalesce(vs.views, 0) as views, coalesce(vs.views_all, 0) as views_all,
                 coalesce(vs.people_all, 0) as people_all, coalesce(xs.hearts, 0) as hearts,
                 coalesce(xs.comments, 0) as comments, coalesce(xs.shares, 0) as shares, coalesce(xs.going, 0) as going,
                 coalesce(os.opens, 0) as opens
               from items i
               left join vstat vs on vs.iid = i.id
               left join xstat xs on xs.iid = i.id
               left join ostat os on os.iid = i.id
               where coalesce(vs.views, 0) > 0 or coalesce(xs.touched, false)
               -- The 300 most seen, then the newest: a page with more never loses its top ones.
               order by 7 desc, i.day desc nulls last
               limit 300) r), '[]'::jsonb),
    'followers', v_followers,
    'audience', case when v_followers >= 100 then (
      with fol as (
        select t.birthday, t.gender, f.follower_id
        from public.town_follows f left join public.town_profiles t on t.user_id = f.follower_id
        where f.target_type = case when p_place is not null then 'place' else 'page' end and f.target_id = v_target
      ),
      aged as (
        select extract(year from age((now() at time zone 'America/Chicago')::date, birthday))::int as age
        from fol where birthday is not null
      )
      select jsonb_build_object(
        'follows', (select count(*) from follows f where f.followed and f.at >= v_start and f.at < v_end),
        'unfollows', (select count(*) from follows f where not f.followed and f.at >= v_start and f.at < v_end),
        'follows_by_day', (select jsonb_agg((select count(*) filter (where f.followed) - count(*) filter (where not f.followed)
                                             from follows f where f.at >= y.a at time zone 'America/Chicago'
                                                              and f.at < y.b at time zone 'America/Chicago') order by y.d)
                           from days y),
        -- Shares of the followers who gave a birthday, 13-17 to 65+, in whole percents.
        'ages', (select jsonb_agg(coalesce(round(100.0 * (select count(*) from aged a where a.age between g.lo and g.hi)
                                                 / nullif((select count(*) from aged), 0)), 0) order by g.lo)
                 from (values (13, 17), (18, 24), (25, 34), (35, 44), (45, 54), (55, 64), (65, 200)) g(lo, hi)),
        'women', case when (select count(gender) from fol) >= 100 then
                   round(100.0 * (select count(*) from fol where gender = 'female') / (select count(gender) from fol)) end,
        'men', case when (select count(gender) from fol) >= 100 then
                 round(100.0 * (select count(*) from fol where gender = 'male') / (select count(gender) from fol)) end,
        -- When followers look at the page's things, in eight three-hour parts of the Town day from midnight.
        'active_times', (select jsonb_agg(coalesce(n, 0) order by h)
                         from generate_series(0, 7) h
                         left join (select (extract(hour from v.at at time zone 'America/Chicago')::int / 3) as hh,
                                           count(*) as n
                                    from views v
                                    where v.at >= v_start and v.at < v_end
                                      and v.user_id in (select follower_id from fol)
                                    group by 1) z on z.hh = h),
        -- The same views by day of the week in Town time, Sunday first (ticket 20).
        'active_days', (select jsonb_agg(coalesce(n, 0) order by d)
                        from generate_series(0, 6) d
                        left join (select extract(dow from v.at at time zone 'America/Chicago')::int as dd, count(*) as n
                                   from views v
                                   where v.at >= v_start and v.at < v_end
                                     and v.user_id in (select follower_id from fol)
                                   group by 1) z on z.dd = d))) end
  ) into v_out;
  return v_out;
end
$$;

revoke execute on function public.insights(text, uuid, int) from public, anon;
grant execute on function public.insights(text, uuid, int) to authenticated;

-- The strip's one number: people who saw the Place's or page's shown Events and News in the last 30 whole Town days,
-- the same as insights(..., 30)'s now.people. Same checks as insights().
create or replace function public.insights_reach(p_place text default null, p_page uuid default null)
returns int
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_source text;
  v_target uuid;
  v_end timestamptz := (date_trunc('day', now() at time zone 'America/Chicago')) at time zone 'America/Chicago';
  v_start timestamptz;
  v_out int;
begin
  if (p_place is null) = (p_page is null) then
    raise exception 'insights_bad_ask';
  end if;
  if p_place is not null then
    select p.id into v_target from public.places p where p.entry_id = p_place;
  else
    select g.id, g.source_name into v_target, v_source from public.town_pages g where g.id = p_page and g.organizer;
  end if;
  if v_target is null then
    raise exception 'insights_no_page';
  end if;
  if not private.runs_as(auth.uid(), p_place, p_page) or auth.uid() is null then
    raise exception 'insights_not_yours';
  end if;
  v_start := (((v_end at time zone 'America/Chicago')::date - 30)::timestamp) at time zone 'America/Chicago';

  with items as (
    select e.id from public.club_events e
    where e.status = 'approved'
      and (case when p_place is not null then e.place_entry_id = p_place or e.as_place = p_place
                else e.as_page = p_page or lower(e.source_name) = lower(v_source) end)
    union all
    select b.id from public.board_items b
    where b.status in ('published', 'archived')
      and (case when p_place is not null then b.place_entry_id = p_place
                else lower(b.source_name) = lower(v_source) end)
  ),
  views as (
    select a.user_id from public.feed_actions a
    where a.action = 'view' and a.item_id in (select id from items) and a.at >= v_start and a.at < v_end
    union all
    select v.user_id from public.news_views v
    where v.item_id in (select id from items) and v.at >= v_start and v.at < v_end
    union all
    select s.user_id from public.insight_actions s
    where s.action = 'seen' and s.target_id in (select id from items) and s.at >= v_start and s.at < v_end
  )
  select count(distinct user_id) into v_out from views;
  return v_out;
end
$$;

revoke execute on function public.insights_reach(text, uuid) from public, anon;
grant execute on function public.insights_reach(text, uuid) to authenticated;
