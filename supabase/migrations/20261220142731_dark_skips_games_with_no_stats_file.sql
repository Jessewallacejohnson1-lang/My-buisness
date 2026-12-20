-- A game that never had a live score and has no stats file of its own (no private.live_feeds row with a url) sends
-- no dark alert: nothing could ever score it live, and its final comes from the morning's away-finals check.
-- Jesse's yes 2026-12-20 (BP app learning-loops ledger rows 25 and 375: the Naples games Dec 13 and 19 alerted at
-- 30 minutes past their start with no file to read). A game that scored live and then went quiet still alerts.
create or replace function private.live_dark(p_now timestamptz default now())
returns table (id uuid, since timestamptz, title text, message text)
language sql
stable
set search_path = ''
as $$
  select e.id, s.since, 'Live score dark: ' || e.title,
         format('No score since %s. ', to_char(s.since at time zone 'America/Chicago', 'FMHH12:MI AM'))
         || coalesce((select string_agg(format('%s: %s (%s).', private.live_source_name(e.id, r.source),
                                               case when r.failed_at = r.tried_at then r.why
                                                    when r.scored_at = r.tried_at then 'scored'
                                                    else 'no new score' end,
                                               to_char(r.tried_at at time zone 'America/Chicago', 'FMHH12:MI AM')), ' '
                                        order by array_position('{school,push,backup}'::text[], r.source))
                      from private.live_reads r where r.event_id = e.id), 'No source has read it.')
  from private.live_games(p_now) g
  join public.club_events e on e.id = g.id
  cross join lateral (select (e.live_score ->> 'at')::timestamptz as at,
                             private.live_start(e.event_date, e.start_time) as starts_at) t
  cross join lateral (select coalesce(t.at, t.starts_at) as since) s
  where case when t.at is not null then t.at < p_now - interval '12 minutes'
             else p_now > t.starts_at + interval '30 minutes' end
    and (t.at is not null
         or exists (select 1 from private.live_feeds f where f.event_id = e.id and f.url is not null))
    and not exists (select 1 from private.live_alerts a
                    where a.event_id = e.id and a.sent_at is not null
                      and not exists (select 1 from private.live_reads r where r.event_id = e.id
                                        and r.source in ('school', 'push') and r.scored_at > a.sent_at))
$$;
