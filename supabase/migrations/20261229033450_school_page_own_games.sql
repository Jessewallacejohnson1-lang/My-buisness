-- A school's page shows only games the school plays in (BP app school-feed 08; Jesse, 2026-12-28: "make permanent
-- change so this wont happen again for schools and find schools with incorrect events").
--
-- A school's calendar also lists the other games of a tournament it hosts or enters: "Princeton Boys Basketball vs
-- Grand Rapids" came from Cathedral's, so `activity_team` put it on Cathedral's page. Read live on 2026-12-28: 16 coming
-- games on three schools' pages (Cathedral 9, Sartell 4, Apollo 3).
--
-- 1. activity_has_event: a game that names its two sides belongs to those sides only (a school, or the co-op it plays
--    in), never to the school whose calendar listed it. A meet, a concert or a game with one side named still goes by
--    `activity_team`. Copied from 20261221201823_school_feed_pages.sql, the newest that makes it; only `teams` changed.
-- 2. Co-ops the old rule hid the lack of: ROCORI's gymnasts compete as Albany (the row's own note: "co-op, host
--    Albany"), and every row whose note says St. Cloud Crush plays as `st-cloud`. Without them their games would leave.
-- 3. Kennedy (preschool to grade 8) listed 19 of Apollo's teams, which take 7th and 8th graders, so 50 of its 64 coming
--    Events were high school. They show only under Apollo (Jesse, 2026-12-07 and 2026-12-28), and no school may list
--    another school's team again: `fielded_by` stays empty. Their season dates go with them (kept in BP app
--    docs/plans/school-feed/assets/08-kennedy-rows-removed.json); nobody starred one.

insert into public.teams (id, name, short_name) values ('albany', 'Albany', 'Albany'), ('st-cloud', 'St. Cloud', 'St. Cloud')
on conflict (id) do nothing;
update public.team_activities set coop = 'albany'
where team_id = 'rocori' and name = 'Gymnastics - Girls' and coop is null;
update public.team_activities set coop = 'st-cloud'
where coop is null and fielded_by is null and note ~* 'co-op' and note ~* '\mcrush\M';

CREATE OR REPLACE FUNCTION public.activity_has_event(a team_activities, e club_events)
 RETURNS boolean
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
  select x.n is not null
    and (coalesce(a.fielded_by, a.team_id) = any(x.teams) or a.coop = any(x.teams))
    and (x.nb = y.ab
         or (e.sport is null and x.nb <> '' and ' ' || y.ab || ' ' like '% ' || x.nb || ' %'
             and not exists (select 1 from public.team_activities r
                             where r.team_id = a.team_id and r.sport_base = x.nb))
         or (e.sport is null and x.n like '%/%'
             and y.ab in (select private.sport_base(p) from unnest(string_to_array(x.n, '/')) p)))
    and case
      when x.ng is not null
        then coalesce(y.ag, x.ng) = x.ng
      else y.ag is not distinct from (
        select r.sport_gender from public.team_activities r
        where r.team_id = coalesce(a.fielded_by, a.team_id) and r.fielded_by is null
          and r.sport_base = x.nb
        order by r.sport_gender is not null,
                 lower(r.name) not like x.nb || '%', r.sort
        limit 1)
    end
    and private.activity_may_have(y.ab, y.ag, x.n, x.nb, x.ng, e.sport is null)
  -- offset 0 keeps each name worked out once: pulled up, every mention of x.nb would run sport_base again.
  from (select z.n, private.sport_base(z.n) as nb, private.sport_gender(z.n) as ng, z.teams
        from (select coalesce(e.sport, e.activity_name) as n,
                     case when cardinality(e.team_ids) >= 2 then e.team_ids
                          else array_append(coalesce(e.team_ids, '{}'), e.activity_team) end || coalesce(e.meet_teams, '{}') as teams) z
        offset 0) x,
       (select private.sport_base(a.name) as ab, private.sport_gender(a.name) as ag offset 0) y
$function$;

delete from public.team_activities where fielded_by is not null;
alter table public.team_activities add constraint team_activities_own_teams_only check (fielded_by is null);
comment on column public.team_activities.fielded_by is
  'Always empty: a school lists only teams it plays in, and a team shared by schools is `coop` (school-feed 08).';
