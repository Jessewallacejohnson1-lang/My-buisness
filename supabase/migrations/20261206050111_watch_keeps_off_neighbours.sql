-- The Watch key keeps off a neighbour's own words (BP app docs/plans/loopholes/issues/23-watch-key-and-neighbours-own-events.md;
-- Jesse's yes 2026-12-05). A neighbour's Event (submitted_by set; a Group's Event too) stays in the job's reach for its
-- own fields only: Interests and their stamp, the category the tagger picks, what, importance and the occasion it names,
-- ages, the map spot, and the photo, audience and describe stamps. Its words, day, place, photo, status and owner are
-- refused, and the key never adds an Event under a neighbour's name. Posts were already out of reach (watch never posts).
-- feed_judge leaves a neighbour's row alone by itself; apply_judged runs with the caller's rights, so this sees its writes.
-- Named to fire first of the row's before-triggers, so it judges the job's own change, not what another trigger adds.
create function private.watch_keeps_off_neighbours() returns trigger
language plpgsql set search_path = '' as $$
declare
  job constant text[] := array['interests', 'interests_tagged_at', 'category', 'what', 'importance', 'occasion', 'ages',
                               'audience_at', 'lat', 'lng', 'no_place', 'spot_looked_at', 'photo_checked_at',
                               'photo_dug_at', 'described_at'];
begin
  if tg_op = 'INSERT' then
    if new.submitted_by is not null then
      raise exception 'the Watch key adds no Event under a neighbour''s name' using errcode = '42501';
    end if;
  elsif (old.submitted_by is not null or new.submitted_by is not null)
        and (to_jsonb(new) - job) is distinct from (to_jsonb(old) - job) then
    raise exception 'the Watch key changes only the job''s own fields on a neighbour''s Event' using errcode = '42501';
  end if;
  return new;
end $$;

create trigger aa_watch_keeps_off_neighbours before insert or update on public.club_events
  for each row when (current_user = 'watch') execute function private.watch_keeps_off_neighbours();
