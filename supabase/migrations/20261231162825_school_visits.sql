-- A school's info night, visit day or registration night shows to families and that school's own people, not the whole
-- town (BP app docs/plans/town-feed/issues/109-school-visits-for-families.md; Jesse, 2026-12-31: "yes to all of them. I
-- agree with this plan"). He got District 742's Middle Level Parent Info Night with no tie to its three schools: the
-- middle school rule held back sports and Knowledge Bowl only.
--
--   club_events.school_visit   the mark. The two audience helpers give it each morning, only when both say so
--                              (sources/models/audience.md, sources/scripts/audience.py). False for every other Event.
--   private.events_shown_to    a marked Event is for whoever picked Families & kids (a Yes to "Do you have kids?" picks
--                              it) or the level it is for (Middle school, High school), follows its school, place or
--                              page, has a friend Going, or is Going or Hearted it. The Town feed, the mix after it, the
--                              Event of the day and the Event calendar all ask this one rule; the school's own page
--                              still lists it.
--
-- The function is 20261230192233_calendar_reads_kept_pairs.sql's, word for word but the middle school rule.
-- Roll back: that file's copy, then `alter table public.club_events drop column school_visit`.

alter table public.club_events add column school_visit boolean not null default false;
comment on column public.club_events.school_visit is
  'A night or day for families to choose, see, sign up for or start at a school: two helpers agreed (sources/scripts/'
  'audience.py). Only families, that school''s followers and level see it: private.events_shown_to. BP app town-feed 109.';

CREATE OR REPLACE FUNCTION private.events_shown_to(p_events uuid[], p_now timestamp with time zone DEFAULT now(), p_reach boolean DEFAULT true, p_dated boolean DEFAULT true)
 RETURNS SETOF uuid
 LANGUAGE plpgsql
 STABLE ROWS 100
 SET search_path TO ''
 SET plan_cache_mode TO 'force_generic_plan'
AS $function$
begin
  return query
  with me as (
    -- Under 18 (ticket 19): from the caller's birthday; signed out or no birthday counts as grown.
    select coalesce(p.interests, '{}'::text[]) as interests,
           p.birthday is null or p.birthday <= (p_now at time zone 'America/Chicago')::date - interval '18 years'
             as adult
    from (select 1) one
    left join public.town_profiles p on p.user_id = auth.uid()
  ),
  -- Going or Hearted: every rule but the age ones lets these through (inside-cards 16).
  mine as materialized (
    select r.event_id as id from public.event_rsvps r where r.user_id = auth.uid() and r.event_id = any(p_events)
    union
    select l.event_id from public.event_likes l where l.user_id = auth.uid() and l.event_id = any(p_events)
  ),
  -- Each City's name on its Events: an importance 1 Event of one is a meeting (follows 03).
  cities as (
    select lower(pg.source_name) as source from public.town_pages pg where pg.slug = 'city'
  ),
  my_pages as (
    select lower(pg.source_name) as source
    from public.town_follows f
    join public.town_pages pg on pg.id = f.target_id
    where f.follower_id = auth.uid() and f.target_type = 'page'
  ),
  my_boards as (
    select b.id
    from public.town_follows f
    join public.city_boards b on b.id = f.target_id
    where f.follower_id = auth.uid() and f.target_type = 'board'
  ),
  -- The Events of the school activities the caller follows (fast-reads 04): each activity starred, and those of a
  -- whole school followed that play under another team's name (a co-op, another school's team). Which Events are an
  -- activity's is kept as Events and activities change (private.activity_events) and looked up here, once a read and
  -- only when a middle school Event asks.
  my_kept as materialized (
    select distinct k.event_id as id
    from private.activity_events_of(array(
      select a.id from public.town_follows f join public.team_activities a on a.id = f.target_id
      where f.follower_id = auth.uid() and f.target_type = 'activity'
      union all
      select a.id from public.town_follows f join public.teams t on t.uuid = f.target_id
      join public.team_activities a on a.team_id = t.id
      where f.follower_id = auth.uid() and f.target_type = 'team'
        and (a.fielded_by is not null or a.coop is not null))) k
  )
  select e.id
  from unnest(p_events) i(id)
  join public.club_events e on e.id = i.id
  cross join me
  cross join lateral (select e.id in (select m.id from mine m) as mine,
                             case when e.interests_tagged_at is not null then e.interests else array[e.category] end as tags,
                             concat_ws(' ', e.title, e.what, e.activity_name) ~* 'knowledge bowl' as bowl) x
  -- Middle school sports and Knowledge Bowl (Jesse, 2026-11-05). A Knowledge Bowl is named in its title, what it is or
  -- its activity ("Quiz competition"), and one that isn't high school's or college's is middle school's, its tag or not:
  -- Kennedy's (K-8) had none (watch-every-place 50).
  cross join lateral (select case when e.interests_tagged_at is null then false else
                               (('middle_school' = any(x.tags) and ('watch_sports' = any(x.tags) or x.bowl))
                                or (x.bowl and not x.tags && array['middle_school', 'high_school', 'college'])) end
                             as young) y
  -- Nobody can sign up any more (watch-every-place 49).
  where (e.signups_closed_by is null or x.mine)
    -- Under 18 never sees what its place keeps to 18+ or 21+ (ticket 19), nor an age mark from 18 up: a host's Filter can
    -- say 19+ or Ages 18–30 (town-feed 52). Going or not.
    and (me.adult or not p_dated
         or not private.adults_only(e.place_entry_id, e.club_id, e.title || ' ' || coalesce(e.description, '')))
    and (me.adult or not p_dated or coalesce((regexp_match(e.ages, '^(?:Ages )?(\d+)(?:\+|–)'))[1]::int, 0) < 18)
    and (not p_reach or (
      -- For college students (onboarding 21): only for those who picked College.
      (not ('college' = any(e.interests) and e.interests_tagged_at is not null)
       or 'college' = any(me.interests) or x.mine)
      -- A City meeting: only for those who follow the City or its board, or picked Town meetings for one the tagger
      -- calls a meeting (town-feed 05, 27; onboarding 21).
      and (not (coalesce(e.importance = 1, false) and exists (select 1 from cities c where c.source = lower(e.source_name)))
           or ('town_meetings' = any(e.interests) and 'town_meetings' = any(me.interests))
           or exists (select 1 from my_pages p where p.source = lower(e.source_name))
           or exists (select 1 from my_boards b where b.id = public.meeting_board(e))
           or x.mine)
      -- Middle school's games: only for those who picked it, follow it (its school or activity, its place, page or Group,
      -- the neighbour who posted it), or have a friend Going. A school visit (town-feed 109) the same, and for those who
      -- picked Families & kids or the level it is for. Asked only of the few that are, in this order: cheap first.
      and (not p_dated or not (y.young or e.school_visit) or x.mine
           or (y.young and 'middle_school' = any(me.interests))
           or (e.school_visit and ('families_kids' = any(me.interests)
                                   or me.interests && array(select l from unnest(x.tags) l where l in ('middle_school', 'high_school'))))
           or exists (select 1 from private.friends_going(array[e.id]))
           or exists (select 1 from public.town_follows f join public.teams t on t.uuid = f.target_id
                      where f.follower_id = auth.uid() and f.target_type = 'team'
                        and (t.id = any((array_append(coalesce(e.team_ids, '{}'), e.activity_team) || coalesce(e.meet_teams, '{}')))
                             -- A school visit names its school by its host or its place ("North Junior High School, St. Cloud").
                             or (e.school_visit and exists (
                                   select 1 from unnest(array[t.name, t.school_name] || t.aliases) n
                                   where lower(n) in (lower(e.source_name), lower(btrim(split_part(e.location, ',', 1))))))))
           or e.id in (select k.id from my_kept k)
           or (e.submitted_by is distinct from auth.uid() and (
                 (e.club_id is null and exists (select 1 from private.my_followed_people() p where p.id = e.submitted_by))
                 or exists (select 1 from public.town_follows f join public.places pl on pl.id = f.target_id
                            where f.follower_id = auth.uid() and f.target_type = 'place'
                              and (pl.entry_id = e.place_entry_id or pl.entry_id = any(e.collab_entry_ids)))
                 or exists (select 1 from my_pages p where p.source = lower(e.source_name))
                 or exists (select 1 from public.club_members m join public.clubs c on c.id = m.club_id
                            where m.user_id = auth.uid() and c.status = 'approved'
                              and c.id = coalesce(e.club_id, case when e.submitted_by is null and e.source_name is not null
                                                                  then private.event_group(e.source_name, e.place_entry_id, e.title) end))))))
    );
end
$function$;

-- The Events already live that two helpers, each on its own, called school visits (107 upcoming school Events read,
-- 2026-12-31: 11 yes from both, no split; a date that repeats one word for word has its answer). Two were followers only
-- (Apollo's and Tech's Parent Info Sessions): families see them now too.
update public.club_events set school_visit = true, followers_only = false
 where id in (
  '96888240-d534-43b6-ac95-80e9106526f3',  -- Apollo Parent Info Session, District 742, 2027-01-07
  '04556088-c4fd-4e54-b51e-bab8f02f5e60',  -- Apollo Registration, Kennedy Community School, 2027-01-14
  '35bcc1cf-10cd-4c90-85b3-412c95d0624e',  -- Language Immersion Information Night, Kennedy Community School, 2027-01-14
  '7e0703c2-a02f-4d08-86ab-b19bad5205ca',  -- Tech Parent Info Session, District 742, 2027-01-14
  '0f3d6ebe-2f89-44b4-9ea5-77dc79a542d6',  -- Discovery Day, St. John's Prep, 2027-01-22
  'dba9a74d-a8f7-4867-8fa9-3bdc4e355c2e',  -- Kindergarten Registration Night, Kennedy Community School, 2027-01-27
  'fcdad5d0-65ef-4af0-98ca-7cf557d607b2',  -- Kennedy Middle Level Information Night, Kennedy Community School, 2027-01-27
  '49b8df0a-4327-4245-a82d-04d74fecd22e',  -- Middle Level Parent Info Night, District 742, 2027-01-28
  'e99cea16-7f43-45ab-91f6-bfd36712abb3',  -- Kindergarten Signing Day, ROCORI School District, 2027-02-09
  'f3fbbad1-6799-43ca-b96a-0757af147b12',  -- Discovery Day, St. John's Prep, 2027-02-15
  'f8346a75-af53-40a7-b671-6cf332451755',  -- Upper School Visit Day, St. John's Prep, 2027-02-24
  'a2c80fb4-88ba-4114-b5b6-15727e55ab95',  -- Discovery Day, St. John's Prep, 2027-03-05
  '8e490ab0-cd36-4a7d-a0dd-d7f83522de3f',  -- Kindergarten Signing Day, ROCORI School District, 2027-04-06
  '0ae850b1-a592-4897-a614-cec7dc2c19e9'  -- Discovery Day, St. John's Prep, 2027-04-16
);
-- The schools each is about, where its host and its place don't say: the District's flyer has North's and South's night
-- both (Kennedy's is an Event of its own), and Apollo's and Tech's are held elsewhere.
update public.club_events e set meet_teams = v.schools
  from (values ('49b8df0a-4327-4245-a82d-04d74fecd22e'::uuid, array['north-junior-high', 'south-junior-high']),
               ('96888240-d534-43b6-ac95-80e9106526f3', array['apollo']),
               ('04556088-c4fd-4e54-b51e-bab8f02f5e60', array['apollo']),
               ('7e0703c2-a02f-4d08-86ab-b19bad5205ca', array['tech'])) v(id, schools)
 where e.id = v.id;

insert into private.two_check_splits (agent, item, settle, answers, down, verdict, split) values
  ('school visit', '96888240-d534-43b6-ac95-80e9106526f3', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('school visit', '04556088-c4fd-4e54-b51e-bab8f02f5e60', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('school visit', '35bcc1cf-10cd-4c90-85b3-412c95d0624e', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('school visit', '7e0703c2-a02f-4d08-86ab-b19bad5205ca', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('school visit', '0f3d6ebe-2f89-44b4-9ea5-77dc79a542d6', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('school visit', 'dba9a74d-a8f7-4867-8fa9-3bdc4e355c2e', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('school visit', 'fcdad5d0-65ef-4af0-98ca-7cf557d607b2', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('school visit', '49b8df0a-4327-4245-a82d-04d74fecd22e', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('school visit', 'e99cea16-7f43-45ab-91f6-bfd36712abb3', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('school visit', 'f3fbbad1-6799-43ca-b96a-0757af147b12', 'both', '[true, true]'::jsonb, 0, 'true', false),
  ('school visit', 'f8346a75-af53-40a7-b671-6cf332451755', 'both', '[true, true]'::jsonb, 0, 'true', false);
