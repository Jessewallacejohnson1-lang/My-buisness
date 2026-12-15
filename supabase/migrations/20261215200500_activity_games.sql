-- A starred program's games for its tab on the Friends tab (BP app friends 18, Jesse's yes by name 2026-12-15):
-- its coming games soonest first, then its last finals newest first, at most 5 in all, each as the card
-- private.event_cards draws (its 'game' carries the teams, colours and score for AgendaGameCard). Adds only.
-- Draft written in the day for the night run: it still needs its database story and a run on PGlite.

create function public.activity_games(p_activity uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with today as (select (now() at time zone 'America/Chicago')::date as d),
  games as (
    select e.id, e.event_date, e.start_time, e.event_date >= (select d from today) as coming
    from public.team_activities a
    join public.club_events e on public.activity_has_event(a, e)
    where a.id = p_activity and e.status = 'approved' and e.cancelled_at is null
      and cardinality(e.team_ids) = 2 and e.sport is not null
  ),
  picked as (
    (select id, 0 as part, event_date, start_time from games where coming
     order by event_date, start_time limit 5)
    union all
    (select id, 1 as part, event_date, start_time from games where not coming
     order by event_date desc, start_time desc limit 5)
  ),
  ranked as (
    select id, row_number() over (order by part,
             case when part = 0 then event_date end, case when part = 0 then start_time end,
             case when part = 1 then event_date end desc, case when part = 1 then start_time end desc) as n
    from picked
  )
  select coalesce(jsonb_agg(ec.card order by r.n), '[]'::jsonb)
  from ranked r
  join private.event_cards(array(select id from ranked where n <= 5)) ec on ec.id = r.id
  where r.n <= 5
$$;

revoke execute on function public.activity_games(uuid) from public;
grant execute on function public.activity_games(uuid) to anon, authenticated;
