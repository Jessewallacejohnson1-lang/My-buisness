-- BP app watch-every-place 68 (Jesse, 2026-12-25): a tournament's own page settles its games' starts and places. public.feed_judge
-- left every game alone; now a fix read from the tournament's page (read_as 'tournament page') may change a game's start, end
-- and place, stamped as every other fix is, so a school's old listing doesn't bring the old one back. Nothing else about
-- a game, and never a take-out. The function is 20261125193107's, with that one condition changed.
--
-- No row changes when this is applied.
-- Roll back: re-run 20261125193107's create or replace function public.feed_judge.

create or replace function public.feed_judge(p_row jsonb)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  r jsonb := p_row;
  fix jsonb := coalesce(p_row->'fix', '{}');
  e public.club_events;
  n public.board_items;
  followed boolean;
  done text := p_row->>'outcome';
  before jsonb;
begin
  if r ? 'event_id' then
    select * into e from public.club_events where id = (r->>'event_id')::uuid for update;
    if not found then return 'gone'; end if;
    followed := exists (select 1 from public.event_rsvps x where x.event_id = e.id)
             or exists (select 1 from public.event_likes x where x.event_id = e.id);
    if done in ('fixed', 'taken out') and (e.status <> 'approved' or e.kind is distinct from 'event' or e.submitted_by is not null
        or e.club_id is not null or e.cancelled_at is not null
        -- A game is its schedule's, but for a start or place its tournament's own page gives (sources/scripts/tournaments.py).
        or (e.sport is not null and not (done = 'fixed' and r->>'read_as' = 'tournament page'
            and not exists (select 1 from jsonb_object_keys(fix) k
                            where k not in ('start_time', 'end_at', 'location', 'place_entry_id', 'moved_at'))))) then
      done := 'left';
    elsif done = 'taken out' and followed then
      done := 'left';
    elsif done = 'taken out' then
      before := jsonb_build_object('status', e.status);
      update public.club_events set status = 'rejected', review_reason = r->>'reason' where id = e.id;
    elsif done = 'fixed' then
      select jsonb_object_agg(k, to_jsonb(e)->k) into before
      from (select jsonb_object_keys(fix) union select 'moved_from' where fix ? 'moved_at') x(k) where to_jsonb(e) ? k;
      update public.club_events set
        title = coalesce(nullif(fix->>'title', ''), title),
        event_date = coalesce((fix->>'event_date')::date, event_date),
        start_time = case when fix ? 'start_time' then fix->>'start_time' else start_time end,
        all_day = case when fix ? 'start_time' then fix->>'start_time' is null else all_day end,
        end_at = case when fix ? 'end_at' then (fix->>'end_at')::timestamptz else end_at end,
        location = coalesce(nullif(fix->>'location', ''), location),
        place_entry_id = case when fix ? 'location' then fix->>'place_entry_id' else place_entry_id end,
        -- The next morning's map spots find the new place's.
        lat = case when fix ? 'location' then null else lat end,
        lng = case when fix ? 'location' then null else lng end,
        spot_looked_at = case when fix ? 'location' then null else spot_looked_at end,
        description = coalesce(nullif(fix->>'description', ''), description),
        about_written_at = case when fix ? 'description' then now() else about_written_at end,
        price = case when fix ? 'price' then nullif(fix->>'price', '') else price end,
        ages = case when fix ? 'ages' then nullif(fix->>'ages', '') else ages end
      where id = e.id;
      if not followed or fix ? 'moved_at' then
        update public.club_events set
          moved_at = case when fix ? 'moved_at' then null else e.moved_at end,
          moved_from = case when fix ? 'moved_at' then null else e.moved_from end
        where id = e.id;
      end if;
    end if;

  elsif r ? 'news_id' then
    select * into n from public.board_items where id = (r->>'news_id')::uuid for update;
    if not found then return 'gone'; end if;
    if done in ('fixed', 'taken out') and n.status <> 'published' then
      done := 'left';
    elsif done = 'taken out' and exists (select 1 from public.news_likes x where x.item_id = n.id) then
      done := 'left';
    elsif done = 'taken out' then
      before := jsonb_build_object('status', n.status);
      update public.board_items set status = 'archived' where id = n.id;
    elsif done = 'fixed' then
      select jsonb_object_agg(k, to_jsonb(n)->k) into before
      from jsonb_object_keys(fix) k where to_jsonb(n) ? k;
      update public.board_items set
        title = coalesce(nullif(fix->>'title', ''), title),
        blurb = coalesce(nullif(fix->>'blurb', ''), blurb),
        ends_on = case when fix ? 'ends_on' then (fix->>'ends_on')::date else ends_on end
      where id = n.id;
    end if;
  end if;

  insert into public.feed_judgments (event_id, news_id, title, read_as, outcome, why, was)
  values ((r->>'event_id')::uuid, (r->>'news_id')::uuid, r->>'title', r->>'read_as', done, left(r->>'why', 600), before);
  return done;
end;
$$;
