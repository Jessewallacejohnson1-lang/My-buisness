-- A team's own page inside its school's page (BP app docs/plans/team-pages, ticket 01; Jesse, 2026-12-07: "make team
-- pages inside schools, like the Johnny's football team... slide through photos of the team and then like a win-loss
-- record and player stats", then "yes buildall" to the mock, https://claude.ai/artifact/VRoUpKTTfC9XH4MtFaAVmm, and on
-- the record: "college updates live. highschool is tracked morning after game day").
--
-- The app found 6 of Saint John's 13 football games this fall, so a record counted from club_events alone is wrong.
-- The season (record, every game's score, the stat tabs) and each player's season line are read from the school's own
-- page by the morning job (sources/scripts/team_seasons.py): a college's SIDEARM stats page, a high school's own
-- page the morning after game day (team-pages 02). A college's record is live: a final the live-scores function
-- writes after the season's last read game counts at once (`team_seasons.live`). A high school's waits for the
-- morning's read.
--
-- High school players (Jesse's yes to question 2): first initial and last name, number and position, only what the
-- school made public; a school's or a parent's ask sets `hidden`, which every re-read keeps.

create table public.team_seasons (
  team_id text not null references public.teams(id) on delete cascade,
  activity_id uuid not null references public.team_activities(id) on delete cascade,
  season text not null check (season ~ '^\d{4}(-\d{2})?$'),
  wins int not null default 0 check (wins >= 0),
  losses int not null default 0 check (losses >= 0),
  ties int not null default 0 check (ties >= 0),
  conf_name text,
  conf_wins int check (conf_wins >= 0),
  conf_losses int check (conf_losses >= 0),
  conf_ties int check (conf_ties >= 0),
  -- Every game read, oldest first: {date "2026-09-05", opponent, team_id (ours for its logo, or null), home,
  -- us, them, round}.
  games jsonb not null default '[]' check (jsonb_typeof(games) = 'array'),
  -- The stats page's tabs in order: {name "Passing", cols ["GP","CMP",...], sort "YDS", leader "Passing",
  -- unit "yds", also "TD"}; the Leaders card shows each tab's top player by `sort`.
  tabs jsonb not null default '[]' check (jsonb_typeof(tabs) = 'array'),
  -- A college with a live stats file: its own finals after the last game read count at once.
  live boolean not null default false,
  source_url text not null,
  read_at timestamptz not null default now(),
  primary key (team_id, activity_id, season)
);
comment on table public.team_seasons is
  'A team''s season as its school publishes it: record, games, stat tabs (BP app team-pages 01).';

create table public.player_season_stats (
  id uuid primary key default gen_random_uuid(),
  team_id text not null references public.teams(id) on delete cascade,
  activity_id uuid not null references public.team_activities(id) on delete cascade,
  season text not null check (season ~ '^\d{4}(-\d{2})?$'),
  uni text check (uni ~ '^\d{1,3}$'),
  name text not null check (length(name) between 2 and 60),
  pos text,
  -- {"Passing": {"GP": 12, "CMP": 426, ...}, "Rushing": {...}}: numbers by the tab and column names in team_seasons.tabs.
  stats jsonb not null check (jsonb_typeof(stats) = 'object'),
  hidden boolean not null default false,
  source_url text not null,
  read_at timestamptz not null default now(),
  unique (team_id, activity_id, season, name)
);
create index player_season_stats_team on public.player_season_stats (activity_id, season) where not hidden;
comment on column public.player_season_stats.hidden is
  'Taken off the page at a school''s or parent''s ask; the morning''s re-read keeps it hidden.';

-- The app reads; only the morning job (the service role) writes.
alter table public.team_seasons enable row level security;
alter table public.player_season_stats enable row level security;
create policy "Team seasons are public" on public.team_seasons for select to anon, authenticated using (true);
create policy "Shown player stats are public" on public.player_season_stats for select to anon, authenticated
  using (not hidden);
grant select on public.team_seasons, public.player_season_stats to anon, authenticated;

-- Where a school's photos are filed (place_photos.entry_id): its place's page and its athletics account's.
alter table public.teams add column photo_entries text[] not null default '{}';
update public.teams set photo_entries = case id
  when 'saint-johns' then '{sju,activities-athletic-sju}'
  when 'saint-benedict' then '{csb,activities-athletic-csb}'
  when 'apollo' then '{apollo-high-school}'
  when 'cathedral' then '{cathedral-high-school}'
  when 'rocori' then '{rocori-high-school}'
  when 'sartell' then '{sartell-high-school}'
  when 'sauk-rapids-rice' then '{sauk-rapids-rice-high-school}'
  when 'tech' then '{tech-high-school}'
  when 'kennedy' then '{kennedy-community-school}'
  else photo_entries end
where local;

-- One activity's team page: its school, its photos (the team's action photo first, then the school's scenes of the
-- sport and its games' own photos, newest first, 8 at most), the season and its live finals, the next game's card,
-- every result newest first, and each player's season line. A team with no season read yet has no record and lists
-- the finals the app has. null for an activity that isn't there.
create or replace function public.team_season(p_activity uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  with a as (
    select a.*, coalesce(a.fielded_by, a.team_id) as owner,
           coalesce(private.sport_gender(a.name),
                    case a.team_id when 'saint-johns' then 'boys' when 'saint-benedict' then 'girls' end) as gender
    from public.team_activities a where a.id = p_activity
  ),
  t as (select t.* from public.teams t join a on t.id = a.team_id),
  s as (select s.* from public.team_seasons s join a on s.activity_id = a.id order by s.read_at desc limit 1),
  -- The activity's own games in the app (a JV or a C-squad's "Basketball · JV" aside).
  g as (
    select e.id, e.event_date, e.start_time, e.occasion, e.final_score, e.team_ids,
           array_position(e.team_ids, a.owner) as side,
           (select k from unnest(e.team_ids) k where k <> a.owner limit 1) as other_id
    from a join public.team_activities ta on ta.id = a.id
    join public.club_events e on public.activity_has_event(ta, e)
    where e.status = 'approved' and e.cancelled_at is null and cardinality(e.team_ids) = 2
      and a.owner = any(e.team_ids) and coalesce(e.sport, '') not like '%·%'
  ),
  last_read as (select max((x ->> 'date')::date) as d from s, jsonb_array_elements(s.games) x),
  -- Our finals that count: every one when no season was read; past the last game read for a live college.
  ours as (
    select g.*, g.final_score[g.side] as us, g.final_score[3 - g.side] as them
    from g
    where g.final_score is not null and cardinality(g.final_score) = 2
      and (not exists (select 1 from s)
           or ((select live from s) and g.event_date > coalesce((select d from last_read), '1900-01-01')))
  ),
  results as (
    select (x ->> 'date')::date as d, x ->> 'opponent' as other_name, x ->> 'team_id' as other_id,
           (x ->> 'home')::boolean as home, (x ->> 'us')::int as us, (x ->> 'them')::int as them,
           x ->> 'round' as round
    from s, jsonb_array_elements(s.games) x
    union all
    select o.event_date, null, o.other_id, o.side = 1, o.us, o.them, o.occasion from ours o
  ),
  photos as (
    select distinct on (p.url) p.url, p.credit, p.kind, p.added_at
    from public.place_photos p, t, a
    where p.status = 'live'
      and ((p.kind = 'action' and p.entry_id = 'team-' || t.id
            and private.event_subject(null, a.name, null) = any(p.subjects))
        or (p.kind = 'scene' and p.entry_id = any(t.photo_entries)
            and private.event_subject(null, a.name, null) = any(p.subjects))
        or (p.kind = 'event' and p.event_id in (select g.id from g)))
      and (a.gender is null or not (p.subjects && array['boys', 'girls']) or a.gender = any(p.subjects))
  )
  select jsonb_build_object(
    'activity', jsonb_build_object('id', a.id, 'name', a.name),
    'team', jsonb_build_object('id', t.uuid, 'slug', t.id, 'name', coalesce(t.school_name, t.name),
                               'short', t.short_name, 'logo', t.logo_url, 'colors', t.colors),
    'photos', (select coalesce(jsonb_agg(jsonb_build_object('url', x.url, 'credit', x.credit)
                                         order by x.kind = 'action' desc, x.added_at desc), '[]')
               from (select * from photos order by kind = 'action' desc, added_at desc limit 8) x),
    'season', (select jsonb_build_object(
                 'season', s.season,
                 'wins', s.wins + (select count(*) from ours where us > them),
                 'losses', s.losses + (select count(*) from ours where us < them),
                 'ties', s.ties + (select count(*) from ours where us = them),
                 'conf', s.conf_name, 'conf_wins', s.conf_wins, 'conf_losses', s.conf_losses, 'conf_ties', s.conf_ties,
                 'points_for', (select sum(us) from results), 'points_against', (select sum(them) from results),
                 'source', s.source_url)
               from s),
    'next', (select jsonb_build_object('id', g.id, 'date', g.event_date, 'time', g.start_time,
                                       'occasion', g.occasion, 'home', g.side = 1,
                                       'other', jsonb_build_object('name', coalesce(o.short_name, o.name, g.other_id),
                                                                   'logo', o.logo_url),
                                       'card', (select ec.card from private.event_cards(array[g.id]) ec))
             from g left join public.teams o on o.id = g.other_id
             where g.final_score is null and g.event_date >= (now() at time zone 'America/Chicago')::date
             order by g.event_date, g.start_time limit 1),
    'results', (select coalesce(jsonb_agg(jsonb_build_object(
                    'date', r.d, 'other', coalesce(o.short_name, r.other_name, o.name, r.other_id),
                    'logo', o.logo_url, 'home', r.home, 'us', r.us, 'them', r.them, 'round', r.round)
                  order by r.d desc), '[]')
                from results r left join public.teams o on o.id = r.other_id),
    'tabs', coalesce((select s.tabs from s), '[]'),
    'players', (select coalesce(jsonb_agg(jsonb_build_object('uni', p.uni, 'name', p.name, 'pos', p.pos,
                                                             'stats', p.stats) order by p.name), '[]')
                from public.player_season_stats p, s
                where p.activity_id = a.id and p.season = s.season and not p.hidden))
  from a, t
$$;
revoke execute on function public.team_season(uuid) from public;
grant execute on function public.team_season(uuid) to anon, authenticated;
