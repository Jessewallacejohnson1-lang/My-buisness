-- Count what Insights needs, from Launch day (BP app docs/plans/business-accounts, ticket 10; Jesse's yes to counting
-- from Launch, 2026-12-05). The Insights page comes later (ticket 11); these rows start now so an Owner's first look
-- already has history. The table of Instagram's numbers and where ours come from: the ticket's assets,
-- 10-instagram-to-ours.md.
--
--   insight_actions   A Place or Organizer page opened, a tap on its directions, website, Facebook or Instagram (phone
--                     once a page has the button), and an Event, post or News card seen outside the Town feed
--                     (Following, a Place or Organizer page, the Event calendar). A table of its own, not feed_actions:
--                     the Town feed, its learning and the Town's numbers read every feed_actions and news_actions row,
--                     and a seen card or a page tap must not move them. Insert only, as feed_actions: who and when are
--                     set here, one row per person, thing and kind a Town day, a row whose thing has gone is skipped.
--   follow_log        A dated line for every follow and unfollow of anything but a person, written by the database
--                     whatever path follows (follow_target, unfollow_target, an account's deletion). Today an
--                     unfollow deletes its row and leaves nothing. A deleted account's lines keep no name.
--   feed_clean_up     Town feed views are kept 90 days, not 60, so Insights' 90 days reach back as far.
--
-- Nobody reads a row of either table through the API, their own included. Insights will read counts through a server
-- call, never who.
--
-- Roll back: the app first (a batch with an insight row would fail), then
-- drop table public.insight_actions; drop function private.insight_actions_once_a_day();
-- drop trigger log_follow on public.town_follows; drop trigger log_unfollow on public.town_follows;
-- drop function private.log_follow(); drop table public.follow_log;
-- and feed_clean_up's 60 days from 20261013130000_town_feed_views.sql.

create table public.insight_actions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users (id) on delete cascade,
  target_type text not null check (target_type in ('place', 'page', 'event', 'news')),
  target_id uuid not null,
  action text not null check (action in ('open', 'directions', 'website', 'facebook', 'instagram', 'phone', 'seen')),
  at timestamptz not null default now(),
  -- A card is seen; a page is opened and tapped.
  constraint insight_actions_kind_fits check ((action = 'seen') = (target_type in ('event', 'news')))
);
-- An account's deletion, and the repeat check, look rows up by these.
create index insight_actions_user_id_idx on public.insight_actions (user_id);
create index insight_actions_target_idx on public.insight_actions (target_id, user_id);

alter table public.insight_actions enable row level security;
revoke all on public.insight_actions from anon, authenticated;
grant insert (target_type, target_id, action) on public.insight_actions to authenticated;
create policy "insert own insight actions" on public.insight_actions
  for insert to authenticated
  with check ((select auth.uid()) = user_id);

-- Security definer: nobody reads this table through the API, the caller included.
create function private.insight_actions_once_a_day()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not (case new.target_type
            when 'place' then exists (select 1 from public.places p where p.id = new.target_id)
            when 'page' then exists (select 1 from public.town_pages p where p.id = new.target_id)
            when 'event' then exists (select 1 from public.club_events e where e.id = new.target_id)
            when 'news' then exists (select 1 from public.board_items b where b.id = new.target_id)
            else false
          end)
     or exists (select 1 from public.insight_actions a
                where a.target_id = new.target_id and a.user_id = new.user_id
                  and a.target_type = new.target_type and a.action = new.action
                  and (a.at at time zone 'America/Chicago')::date = (new.at at time zone 'America/Chicago')::date) then
    return null;
  end if;
  return new;
end
$$;
revoke execute on function private.insight_actions_once_a_day() from public, anon, authenticated;

create trigger insight_actions_once_a_day
  before insert on public.insight_actions
  for each row execute function private.insight_actions_once_a_day();

create table public.follow_log (
  id uuid primary key default gen_random_uuid(),
  target_type text not null,
  target_id uuid not null,
  -- Who, for the server alone (followers or not, each person once); emptied when the account goes.
  follower_id uuid references auth.users (id) on delete set null,
  followed boolean not null,
  at timestamptz not null default now()
);
create index follow_log_target_idx on public.follow_log (target_id, at);
create index follow_log_follower_idx on public.follow_log (follower_id);

alter table public.follow_log enable row level security;
revoke all on public.follow_log from anon, authenticated;

create function private.log_follow()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    insert into public.follow_log (target_type, target_id, follower_id, followed)
    values (new.target_type, new.target_id, new.follower_id, true);
  else
    -- An account being deleted takes its follows with it: those unfollow lines keep no name.
    insert into public.follow_log (target_type, target_id, follower_id, followed)
    values (old.target_type, old.target_id,
            case when exists (select 1 from auth.users u where u.id = old.follower_id) then old.follower_id end, false);
  end if;
  return null;
end
$$;
revoke execute on function private.log_follow() from public, anon, authenticated;

-- A person followed is never logged: Insights are a Place's, a page's, a team's.
create trigger log_follow
  after insert on public.town_follows
  for each row when (new.target_type <> 'profile') execute function private.log_follow();
create trigger log_unfollow
  after delete on public.town_follows
  for each row when (old.target_type <> 'profile') execute function private.log_follow();

-- As 20261013130000_town_feed_views.sql, at 90 days.
create or replace function private.feed_clean_up(p_now timestamptz default now())
returns void
language sql
set search_path = ''
as $$
  delete from public.feed_actions where action = 'view' and at < p_now - interval '90 days'
$$;
revoke execute on function private.feed_clean_up(timestamptz) from public, anon, authenticated;
