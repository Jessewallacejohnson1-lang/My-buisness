-- The Event calendar leaves out high school and middle school games, but for a Big game or one whose team the reader
-- follows (Jesse, 2026-12-08: "leave out school games highschool or under unless its a substantial game"; yes to
-- followers keeping theirs, the Block Party tab's Sports pick and Kennedy's middle school games following the rule).
-- The Town feed's own rule since game-card 38. A Big game is Importance 4 or 5 (both helpers, importance.py). College
-- games, junior hockey (Norsemen, Lumberjacks) and a school's plays, concerts and clubs stay.
--
--   private.calendar_games_out(ids)   the school games among ids the caller doesn't get: not Big, no team or activity
--                                     of theirs followed. Signed out (the copy's job): every school game not Big.
--   private.town_calendar_build       less those.
--   private.town_calendar_copy        `for_all` less those; the copy still holds them for their followers.
--   public.get_town_calendar          signed in, less those.
--
-- Roll back: re-run 20261207210246_calendar_signed_in_copy.sql from `create or replace function
-- private.town_calendar_build` to its end, then `drop function private.calendar_games_out(uuid[])`.

create function private.calendar_games_out(p_events uuid[])
returns setof uuid
language sql
stable
security invoker
set search_path = ''
as $$
  select e.id
  from unnest(p_events) i(id)
  join public.club_events e on e.id = i.id
  -- A game is what draws the game card: two teams and a sport (the Town feed's test).
  where cardinality(e.team_ids) = 2 and e.sport is not null
    and e.interests_tagged_at is not null and e.interests && array['high_school', 'middle_school']
    and coalesce(e.importance, 0) < 4
    -- Its team, its activity or an activity its school fields, followed: events_shown_to's middle school follows.
    and not exists (select 1 from public.town_follows f join public.teams t on t.uuid = f.target_id
                    where f.follower_id = auth.uid() and f.target_type = 'team'
                      and t.id = any(array_append(e.team_ids, e.activity_team)))
    and not exists (select 1 from public.town_follows f join public.team_activities a on a.id = f.target_id
                    where f.follower_id = auth.uid() and f.target_type = 'activity' and public.activity_has_event(a, e))
    and not exists (select 1 from public.town_follows f join public.teams t on t.uuid = f.target_id
                    join public.team_activities a on a.team_id = t.id
                    where f.follower_id = auth.uid() and f.target_type = 'team'
                      and (a.fielded_by is not null or a.coop is not null) and public.activity_has_event(a, e))
$$;
revoke execute on function private.calendar_games_out(uuid[]) from public;
grant execute on function private.calendar_games_out(uuid[]) to anon, authenticated;

create or replace function private.town_calendar_build(p_now timestamptz)
returns table (card jsonb)
language sql
stable
security invoker
set search_path = public
as $$
  with year as (
    select array(select private.town_calendar_events(p_now)) as ids
  ),
  -- Who may see it (codebase-health-3 01), as the Town feed asks; a school game only Big or followed.
  picked as (
    select e.id, e.event_date, e.title
    from public.club_events e
    where e.id in (select s.id from year y, private.events_shown_to(y.ids, p_now) s(id)
                   except
                   select h.id from year y, private.events_hidden_by(y.ids) h(id)
                   except
                   select g.id from year y, private.calendar_games_out(y.ids) g(id))
  )
  -- The Event card, asked once for all of the rows.
  select ec.card
  from picked p
  join private.event_cards(array(select x.id from picked x)) ec on ec.id = p.id
  order by p.event_date, p.title, p.id
$$;

-- The copy's `for_all` changes: its readers go first, then the copy, then both again as they were.
drop function private.town_calendar_copied();
drop function private.town_calendar_fresh(timestamptz);
drop materialized view private.town_calendar_copy;

-- Built with no one signed in (the job has no auth.uid()), in the calendar's order.
create materialized view private.town_calendar_copy as
  with picked as materialized (
    select e.id, e.event_date, e.title, e.submitted_by
    from public.club_events e
    where e.id in (select private.town_calendar_events(now()))
  ),
  for_all as materialized (
    select s.id from private.events_shown_to(array(select p.id from picked p), now()) s(id)
    except
    select g.id from private.calendar_games_out(array(select p.id from picked p)) g(id)
  )
  select row_number() over (order by p.event_date, p.title, p.id) as ord,
         p.id, p.submitted_by, ec.card,
         p.id in (select f.id from for_all f) as for_all,
         date_trunc('month', (now() at time zone 'America/Chicago')::date)::date as first_day,
         now() as built_at
  from picked p
  join private.event_cards(array(select x.id from picked x)) ec on ec.id = p.id;
create unique index town_calendar_copy_ord_idx on private.town_calendar_copy (ord);
revoke all on private.town_calendar_copy from public, anon, authenticated;

create function private.town_calendar_fresh(p_now timestamptz)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select abs(extract(epoch from p_now - now())) < 600
     and exists (select 1 from private.town_calendar_copy c
                 where c.first_day = date_trunc('month', (p_now at time zone 'America/Chicago')::date)::date
                   and c.built_at > now() - interval '10 minutes')
$$;
revoke execute on function private.town_calendar_fresh(timestamptz) from public;
grant execute on function private.town_calendar_fresh(timestamptz) to anon, authenticated;

create function private.town_calendar_copied()
returns table (ord bigint, id uuid, submitted_by uuid, card jsonb, for_all boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select c.ord, c.id, c.submitted_by, c.card, c.for_all from private.town_calendar_copy c
$$;
revoke execute on function private.town_calendar_copied() from public;
grant execute on function private.town_calendar_copied() to anon, authenticated;

create or replace function public.get_town_calendar(p_now timestamptz default now())
returns table (card jsonb)
language plpgsql
stable
security invoker
set search_path = public
as $$
begin
  if not private.town_calendar_fresh(p_now) then
    return query select b.card from private.town_calendar_build(p_now) b;
    return;
  end if;

  if auth.uid() is null then
    return query select c.card from private.town_calendar_copied() c where c.for_all order by c.ord;
    return;
  end if;

  return query
  with copied as materialized (
    select c.id, c.card from private.town_calendar_copied() c where c.submitted_by is distinct from auth.uid()
  ),
  -- The reader's own Events, built now.
  own as materialized (
    select o.id from private.town_calendar_events(p_now, auth.uid()) o(id)
  ),
  asked as (
    select array(select c.id from copied c union all select o.id from own o) as ids
  ),
  shown as materialized (
    select s.id from asked a, private.events_shown_to(a.ids, p_now) s(id)
    except
    select h.id from asked a, private.events_hidden_by(a.ids) h(id)
    except
    select g.id from asked a, private.calendar_games_out(a.ids) g(id)
  ),
  -- Going or hearted: these cards take the reader's Going, heart and both counts.
  mine as materialized (
    select r.event_id as id from public.event_rsvps r where r.user_id = auth.uid()
    union
    select l.event_id from public.event_likes l where l.user_id = auth.uid()
  ),
  going as materialized (
    select g.event_id, g.n from private.card_going(array(select m.id from mine m)) g
  ),
  friends as materialized (
    select f.event_id, f.people, f.last_at from private.friends_going(array(select s.id from shown s)) f
  ),
  cards as (
    select c.id,
           c.card
           || case when m.id is null then '{}'::jsonb else jsonb_build_object(
                'going', exists (select 1 from public.event_rsvps r where r.event_id = c.id and r.user_id = auth.uid()),
                'hearted', exists (select 1 from public.event_likes l where l.event_id = c.id and l.user_id = auth.uid()),
                'going_count', coalesce(g.n, 0),
                'heart_count', private.heart_count(c.id)) end
           || case when f.event_id is null then '{}'::jsonb else jsonb_build_object(
                'friends_going', f.people,
                'friends_going_at', f.last_at) end as card
    from copied c
    join shown s on s.id = c.id
    left join mine m on m.id = c.id
    left join going g on g.event_id = c.id
    left join friends f on f.event_id = c.id
    union all
    select ec.id, ec.card
    from private.event_cards(array(select o.id from own o join shown s on s.id = o.id)) ec
  )
  select x.card from cards x
  order by (x.card->>'event_date')::date, x.card->>'title', x.id;
end
$$;
