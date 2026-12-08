-- Claims in Jesse's Review (BP app docs/plans/business-accounts, ticket 04; Jesse's "yes to all" at Check-in 1,
-- 2026-12-07). Every Claim no email code proved waits for Jesse: he reads it in Review, calls the number the Place
-- lists, and taps Approve or turns it down (decide_claim, 20261206170529_place_claims.sql, unchanged).
--
--   review_claims()        Jesse's admin account only: every waiting and linked Claim, with what he decides from: the
--                          Place, the full name typed at sign-up (Jesse only, 2026-12-07 Q3), the name the owner
--                          typed, which proof failed, and the number the Place lists.
--   place_claims.told      the state the 5-minute job last told someone about, so each alert goes once.
--   private.tell_claims()  every 5 minutes: Jesse's phone when a Claim has waited 15 minutes with no live email code
--                          (an owner typing their code never buzzes him); the owner's phone when Jesse's decision, or
--                          a rival's link, decided theirs (Q1: one push per Claim, no switch). Through private.push,
--                          the one sender (20261207211804_launch_alerts.sql). pg_net only queues a send, so a lost
--                          one is caught by the 8 AM email, not by `told`.
--   morning_problems       20261206043658_ai_check_alert.sql's line for line, plus one line naming the Claims that
--                          have waited over a day.
--
-- Roll back: select cron.unschedule('tell-claims'); drop function private.tell_claims(), public.review_claims();
-- alter table public.place_claims drop column told; put morning_problems back from 20261206043658_ai_check_alert.sql.

alter table public.place_claims
  add column if not exists told text check (told in ('waiting', 'linked', 'turned_down'));

-- What failed, in the app's words (ReviewClaim.proofLine): 'skipped' (no code asked for, though the Place has an email
-- of its own), 'no_site' (the Place has no email of its own), 'ran_out', 'tries' (five wrong), 'live' (a code is out).
create function public.review_claims()
returns table (id uuid, state text, kind text, target text, place text, logo text, phone text, who text, typed text,
               rung text, code_email text, proof text, created_at timestamptz, decided_at timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.is_admin() then raise exception 'claim_admin_only' using errcode = '42501'; end if;
  return query
    select c.id, c.state, c.kind, c.target,
           coalesce(p.name, g.name), coalesce(p.logo_url, g.picture),
           case when c.state = 'waiting' then private.phone_key(f.phone) end,
           coalesce(nullif(btrim(concat_ws(' ', btrim(t.first_name), btrim(t.last_name))), ''), btrim(t.display_name)),
           c.typed,
           case when c.state <> 'waiting' then null
                when k.claim_id is null then
                  case when private.claim_domain(c.kind, c.target) is null then 'no_site' else 'skipped' end
                when k.tries >= 5 then 'tries'
                when k.expires_at < now() then 'ran_out'
                else 'live' end,
           case when c.state = 'waiting' then k.email end,
           c.proof, c.created_at, c.decided_at
    from public.place_claims c
    left join public.places p on c.kind = 'place' and p.entry_id = c.target
    left join public.town_pages g on c.kind = 'page' and g.id::text = c.target
    left join public.place_facts f on c.kind = 'place' and f.entry_id = c.target
    left join public.town_profiles t on t.user_id = c.user_id
    left join private.claim_codes k on k.claim_id = c.id
    where c.state in ('waiting', 'linked')
    order by c.state desc, case when c.state = 'waiting' then c.created_at end, c.decided_at desc;
end;
$$;

-- The 5-minute job. A Claim made before this file, or decided over a day ago, is never told.
create function private.tell_claims()
returns void
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  r record;
  v_jesse uuid[] := array(select u.id from auth.users u where u.raw_app_meta_data -> 'admin' = 'true'::jsonb);
begin
  for r in
    select c.id, coalesce(nullif(btrim(concat_ws(' ', btrim(t.first_name), btrim(t.last_name))), ''),
                          btrim(t.display_name), 'Someone') as who,
           coalesce(p.name, g.name) as place
    from public.place_claims c
    left join public.places p on c.kind = 'place' and p.entry_id = c.target
    left join public.town_pages g on c.kind = 'page' and g.id::text = c.target
    left join public.town_profiles t on t.user_id = c.user_id
    where c.state = 'waiting' and c.told is null
      and c.created_at < now() - interval '15 minutes' and c.created_at > now() - interval '1 day'
      and not exists (select 1 from private.claim_codes k
                      where k.claim_id = c.id and k.expires_at >= now() and k.tries < 5)
    for update of c skip locked
  loop
    perform private.push(v_jesse, 'claim', 'New Claim', r.who || ' wants to run ' || r.place || '.');
    update public.place_claims set told = 'waiting' where place_claims.id = r.id;
  end loop;

  for r in
    select c.id, c.user_id, c.state, coalesce(p.name, g.name) as place
    from public.place_claims c
    left join public.places p on c.kind = 'place' and p.entry_id = c.target
    left join public.town_pages g on c.kind = 'page' and g.id::text = c.target
    where ((c.state = 'linked' and c.proof = 'jesse') or c.state = 'turned_down')
      and c.told is distinct from c.state and c.decided_at > now() - interval '1 day'
    for update of c skip locked
  loop
    perform private.push(array[r.user_id], 'claim', null,
      case when r.state = 'linked' then r.place || ' is yours. You can post as it now.'
           else 'We couldn''t confirm you run ' || r.place || '. Write to blockparty.mn.app@gmail.com' end);
    update public.place_claims set told = r.state where place_claims.id = r.id;
  end loop;
end;
$$;

revoke execute on function public.review_claims() from public, anon;
grant execute on function public.review_claims() to authenticated;
revoke execute on function private.tell_claims() from public, anon, authenticated;

select cron.schedule('tell-claims', '*/5 * * * *', $$select private.tell_claims()$$);

-- morning_problems as 20261206043658_ai_check_alert.sql made it, with the Claims line after the waiting posts' line.
create or replace function private.morning_problems(p_now timestamptz default now())
returns setof text
language plpgsql
stable
set search_path = ''
as $$
declare
  v_today date := (p_now at time zone 'America/Chicago')::date;
  v_report text;
  v_line text;
  v_pages int;
  v_failed int;
  v_events int;
  v_n int;
  v_level int;
begin
  -- The morning run: its report row (smooth-mornings 10), any step it says failed, its numbers.
  select r.report into v_report from public.morning_reports r where r.day = v_today;
  if v_report is null then
    return next 'No morning report today: the morning run didn''t finish.';
  else
    for v_line in select left(m[1], 200) from regexp_matches(v_report, '^\[morning\] (.+ failed: .*)$', 'gn') m loop
      return next 'A morning step failed: ' || v_line;
    end loop;
    v_pages := (regexp_match(v_report, '^- Pages: (\d+) fetched', 'n'))[1]::int;
    v_failed := (regexp_match(v_report, '^- Failed today: (\d+)', 'n'))[1]::int;
    v_events := (regexp_match(v_report, '^- Events: (\d+) new', 'n'))[1]::int;
    if v_pages is null or v_failed is null or v_events is null then
      return next 'The morning report has no Pages, Failed today or Events line, so it couldn''t be checked.';
    end if;
    if v_events = 0 then
      return next 'The morning run added 0 Events.';
    end if;
    -- More than 1 in 10 pages (Jesse, 2026-10-31). Oct 31: 2 of 242.
    if v_failed * 10 > v_pages then
      return next format('%s of %s pages failed this morning.', v_failed, v_pages);
    end if;
    -- Apify's spend: the report's own line, once when it passes 3/4 of the cap and once when it reaches the cap.
    -- Looking back skips a morning with no line ("spend unknown") or no report. With nothing to look back to, a morning
    -- already past a line says so: one extra email is better than a missed one.
    v_level := private.apify_level(v_report);
    if v_level > coalesce((select private.apify_level(r.report) from public.morning_reports r
                           where r.day < v_today and private.apify_level(r.report) is not null
                           order by r.day desc limit 1), 0) then
      return next (regexp_match(v_report, '^Apify: .*$', 'n'))[1];
    end if;
  end if;

  -- Neighbours' posts and new Groups waiting for Jesse's Review (launch-ready 17), how many and the oldest's age, never
  -- their words: the instant check couldn't answer (or a Group's two readings split), the day's 10 were used, or the app
  -- never reached it. A post or Group under 15 minutes old may still be in its check.
  for v_line in
    select format('%s %s waiting for your Review. %s waited %s.', w.n,
                  case when w.n = 1 then w.one || ' is' else w.one || 's are' end,
                  case when w.n = 1 then 'It has' else 'The oldest has' end,
                  case when a.age < interval '1 hour' then 'under an hour'
                       when a.age < interval '2 hours' then '1 hour'
                       when a.age < interval '48 hours' then floor(extract(epoch from a.age) / 3600) || ' hours'
                       else floor(extract(epoch from a.age) / 86400) || ' days' end)
    from (select 1 as k, 'neighbour post' as one, count(*)::int as n, min(e.created_at) as oldest
          from public.club_events e
          where e.submitted_by is not null and e.status = 'pending' and e.created_at < p_now - interval '15 minutes'
          union all
          select 2, 'new group', count(*)::int, min(c.created_at)
          from public.clubs c
          where c.status = 'pending' and c.created_at < p_now - interval '15 minutes') w
    cross join lateral (select p_now - w.oldest as age) a
    where w.n > 0
    order by w.k
  loop
    return next v_line;
  end loop;

  -- Claims waiting for Jesse's Approve over a day (business-accounts 04), oldest first: the Place and how long.
  select count(*)::int,
         string_agg(format('%s (%s %s)', coalesce(p.name, g.name), d.n, case when d.n = 1 then 'day' else 'days' end),
                    ', ' order by c.created_at)
    into v_n, v_line
  from public.place_claims c
  left join public.places p on c.kind = 'place' and p.entry_id = c.target
  left join public.town_pages g on c.kind = 'page' and g.id::text = c.target
  cross join lateral (select floor(extract(epoch from p_now - c.created_at) / 86400)::int as n) d
  where c.state = 'waiting' and c.created_at < p_now - interval '24 hours';
  if v_n > 0 then
    return next format('%s %s waiting over a day: %s.', v_n, case when v_n = 1 then 'Claim' else 'Claims' end, v_line);
  end if;

  -- Live scores refused or failing (ticket 05 makes a refusal fail the run). pg_cron's rare startup timeout is noise.
  for v_line, v_n in
    select split_part(d.return_message, E'\n', 1), count(*)::int
    from cron.job_run_details d
    join cron.job j on j.jobid = d.jobid
    where j.jobname = 'live-scores' and d.status = 'failed' and d.start_time > p_now - interval '24 hours'
      and d.return_message is distinct from 'job startup timeout'
    group by 1
    order by max(d.start_time) desc
  loop
    return next format('Live scores failed %s %s since yesterday: %s', v_n,
                       case when v_n = 1 then 'time' else 'times' end, left(v_line, 200));
  end loop;

  -- A game the live-scores job listened to for 30 minutes with no score saved (SIDEARM moved its files on Oct 29
  -- and nothing failed). Which games and when it listens are private.live_games' (start minus 15 minutes, one
  -- game per file a day), worked out the same way here because a game with its final in drops out of that one.
  for v_line in
    with games as (
      select e.title, e.live_score, private.sidearm_file(e.source_name, e.sport) as file, e.event_date,
             (e.event_date + make_interval(mins => (t.m[1]::int % 12) * 60 + coalesce(t.m[2], '0')::int
                                                   + case when t.m[3] = 'p' then 720 else 0 end))
               at time zone 'America/Chicago' as starts_at
      from public.club_events e
      cross join lateral (select regexp_match(lower(btrim(e.start_time)), '^(\d{1,2})(?::(\d{2}))?\s*([ap])\.?m\.?$') as m) t
      where e.team_ids is not null and e.cancelled_at is null and e.status = 'approved'
        and e.event_date between v_today - 1 and v_today and t.m is not null
    )
    select format('Live scores heard nothing from %s (%s).', g.title,
                  to_char(g.starts_at at time zone 'America/Chicago', 'Dy FMHH12:MI AM'))
    from games g
    where g.file is not null and g.live_score is null
      and g.starts_at + interval '15 minutes' > p_now - interval '24 hours'
      and g.starts_at + interval '15 minutes' <= p_now
      and (select count(*) from games o where o.file = g.file and o.event_date = g.event_date) = 1
    order by g.starts_at
  loop
    return next v_line;
  end loop;

  -- A group's calendar not read in over a day: its Coming up still shows the last copy.
  for v_line in
    select format('The %s calendar hasn''t been read since %s.', c.name,
                  coalesce(to_char(c.calendar_read_at at time zone 'America/Chicago', 'Mon FMDD'), 'it was added'))
    from public.clubs c
    where c.calendar_id is not null and c.status = 'approved'
      and (c.calendar_read_at is null or c.calendar_read_at < p_now - interval '26 hours')
    order by c.name
  loop
    return next v_line;
  end loop;

  -- A calendar read this morning with nothing on it for the next 2 weeks.
  for v_line in
    select format('The %s calendar has nothing on it for the next 2 weeks.', c.name)
    from public.clubs c
    where c.calendar_id is not null and c.status = 'approved' and c.calendar_read_at >= p_now - interval '26 hours'
      and not exists (select 1 from jsonb_array_elements(coalesce(c.calendar, '[]'::jsonb)) m
                      where m ->> 'day' between to_char(v_today, 'YYYY-MM-DD') and to_char(v_today + 13, 'YYYY-MM-DD'))
    order by c.name
  loop
    return next v_line;
  end loop;

  -- The first meeting in the coming week that a group's page promises and its fresh calendar doesn't have at
  -- that time and place.
  for v_line in
    select distinct on (c.name)
           format('%s: the page says %s, but its calendar has no %s on %s%s. Check the page''s top line.',
                  c.name, concat_ws(' · ', c.schedule, c.location), r ->> 'what',
                  to_char((r ->> 'day')::date, 'Dy Mon FMDD'),
                  coalesce(' at ' || to_char(('2000-01-01 ' || (r ->> 'time'))::timestamp, 'FMHH12:MI AM'), ''))
    from public.clubs c
    cross join lateral jsonb_array_elements(public.group_meetings(c.meets, v_today, 10)) r
    where c.calendar_id is not null and c.status = 'approved' and c.calendar_read_at >= p_now - interval '26 hours'
      and (r ->> 'day')::date <= v_today + 7
      and not exists (select 1 from jsonb_array_elements(coalesce(c.calendar, '[]'::jsonb)) m
                      where m ->> 'day' = r ->> 'day'
                        and (r ->> 'time' is null or m ->> 'time' = r ->> 'time')
                        and (coalesce(r ->> 'where', c.location) is null
                             or m ->> 'where' = coalesce(r ->> 'where', c.location)))
    order by c.name, r ->> 'day', r ->> 'time'
  loop
    return next v_line;
  end loop;

  -- Reports waiting: on an Event or post still showing, as public.list_reports lists them, oldest first.
  for v_line in
    select format('A report is waiting on %s: %s. See the Review queue.',
                  case when e.kind = 'post' then 'a neighbour''s post' else format('"%s"', e.title) end,
                  string_agg(distinct replace(r.reason, '_', ' '), ', '))
    from public.reports r
    join public.club_events e on e.id = r.event_id
    where e.status = 'approved'
    group by e.id, e.kind, e.title
    order by min(r.at)
  loop
    return next v_line;
  end loop;

  -- Chat reports not settled: how many and why, nothing the message said or who sent it.
  select count(*)::int, string_agg(distinct replace(c.reason, '_', ' '), ', ') into v_n, v_line
  from private.chat_reports c
  where c.resolved_at is null;
  if v_n > 0 then
    return next format('%s chat %s waiting: %s. See the Review queue.', v_n,
                       case when v_n = 1 then 'report is' else 'reports are' end, v_line);
  end if;
  -- The weather tracker (BP app school-activities 08): its runs refused or failing, the weather not read in 3 hours
  -- (or never, 3 hours after it began), or its last failure in the past day. pg_cron's rare startup timeout is noise.
  for v_line, v_n in
    select split_part(d.return_message, E'\n', 1), count(*)::int
    from cron.job_run_details d
    join cron.job j on j.jobid = d.jobid
    where j.jobname = 'weather' and d.status = 'failed' and d.start_time > p_now - interval '24 hours'
      and d.return_message is distinct from 'job startup timeout'
    group by 1
    order by max(d.start_time) desc
  loop
    return next format('The weather tracker failed %s %s since yesterday: %s', v_n,
                       case when v_n = 1 then 'time' else 'times' end, left(v_line, 200));
  end loop;
  for v_line in
    select format('The weather tracker hasn''t read the weather since %s.',
                  to_char(w.alerts_read_at at time zone 'America/Chicago', 'Mon FMDD FMHH12:MI AM'))
    from private.weather w
    where w.alerts_read_at < p_now - interval '3 hours'
    union all
    select 'The weather tracker has never read the weather.'
    from private.weather w
    where w.alerts_read_at is null and w.began_at < p_now - interval '3 hours'
    union all
    select format('The weather tracker failed at %s: %s',
                  to_char(w.error_at at time zone 'America/Chicago', 'Mon FMDD FMHH12:MI AM'), w.error)
    from private.weather w
    where w.error_at > p_now - interval '24 hours'
  loop
    return next v_line;
  end loop;
end;
$$;

revoke execute on function private.morning_problems(timestamptz) from public;
