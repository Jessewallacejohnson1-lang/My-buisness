-- Today's games on Search's Sports page (BP app game-card 45; Jesse's yes, 2026-12-08: "nfl chip but its automatically
-- open and has colors", then "yes and show live games if there are any"). The Event calendar left out school games
-- that morning unless Big or followed (20261208151536_calendar_school_games); this read gives every one back, for one
-- day, so anyone can still find them.
--
--   public.get_day_games(day, now)   every public game that day (two teams and a sport, approved, not called off, not
--                                    for followers or friends alone: a far-away game is followers-only by the
--                                    readers' 20-mile rule), as Event cards, by the calendar's rules of who may see an
--                                    Event (events_shown_to less events_hidden_by) but not calendar_games_out. A game
--                                    with a team or activity the reader follows first, then by start time and title.
--                                    Built each read: a day is about 15 cards, not the calendar's year.
--
-- Roll back: `drop function public.get_day_games(date, timestamptz)`.

create function public.get_day_games(p_day date default (now() at time zone 'America/Chicago')::date,
                                     p_now timestamptz default now())
returns table (card jsonb)
language sql
stable
security invoker
set search_path = ''
as $$
  with day as (
    select array(
      select e.id from public.club_events e
      where e.status = 'approved' and e.kind = 'event' and e.event_date = p_day
        and cardinality(e.team_ids) = 2 and e.sport is not null
        and e.club_id is null
        and not coalesce(e.followers_only, false)
        and not coalesce(e.friends_only, false)
        and e.cancelled_at is null) as ids
  ),
  shown as (
    select s.id from day d, private.events_shown_to(d.ids, p_now) s(id)
    except
    select h.id from day d, private.events_hidden_by(d.ids) h(id)
  ),
  -- A team, or an activity, the reader follows: as calendar_games_out asks it.
  followed as (
    select e.id
    from public.club_events e
    where e.id in (select s.id from shown s)
      and (exists (select 1 from public.town_follows f join public.teams t on t.uuid = f.target_id
                   where f.follower_id = auth.uid() and f.target_type = 'team'
                     and t.id = any(array_append(e.team_ids, e.activity_team)))
           or exists (select 1 from public.town_follows f join public.team_activities a on a.id = f.target_id
                      where f.follower_id = auth.uid() and f.target_type = 'activity'
                        and public.activity_has_event(a, e)))
  )
  select ec.card
  from private.event_cards(array(select s.id from shown s)) ec
  join public.club_events e on e.id = ec.id
  order by ec.id in (select f.id from followed f) desc,
           private.start_minutes(e.start_time) nulls last, e.title, e.id
$$;
revoke execute on function public.get_day_games(date, timestamptz) from public;
grant execute on function public.get_day_games(date, timestamptz) to anon, authenticated;
