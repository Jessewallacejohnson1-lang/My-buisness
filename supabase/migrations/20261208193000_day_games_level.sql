-- Games today's order and the list behind its pill (BP app game-card 45; Jesse's yes, 2026-12-08: "knowing what's
-- happening first is either something that's live or it goes based off like popularity. So like professional, college,
-- high school", with the picks: junior hockey with college, a followed team first inside each level, the list's
-- headings by level). get_day_games now gives each card its level and orders by it:
--
--   level   1 college, junior hockey and any game no school tag marks; 2 high school; 3 middle school. 0, pro, has no
--           game in the data yet: it comes with a tag that marks one.
--   order   level, then a followed team's game, then start time and title. The phone puts games on now first and those
--           over last, from the live scores it holds.
--
-- Roll back: re-run 20261208170417_day_games.sql after `drop function public.get_day_games(date, timestamptz)`.

drop function public.get_day_games(date, timestamptz);

create function public.get_day_games(p_day date default (now() at time zone 'America/Chicago')::date,
                                     p_now timestamptz default now())
returns table (card jsonb, level int)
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
  select ec.card, lv.level
  from private.event_cards(array(select s.id from shown s)) ec
  join public.club_events e on e.id = ec.id
  cross join lateral (select case when 'middle_school' = any(e.interests) then 3
                                  when 'high_school' = any(e.interests) then 2
                                  else 1 end as level) lv
  order by lv.level,
           ec.id in (select f.id from followed f) desc,
           private.start_minutes(e.start_time) nulls last, e.title, e.id
$$;
revoke execute on function public.get_day_games(date, timestamptz) from public;
grant execute on function public.get_day_games(date, timestamptz) to anon, authenticated;
