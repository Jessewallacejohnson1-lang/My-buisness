-- A place named two ways is no move (BP app docs/plans/watch-every-place, ticket 57; Jesse's yes
-- 2026-11-28). One place often has two ids (two registry entries for one building, a host's stand-in
-- id), and the afternoon and evening re-reads swap its text between the name and the street address,
-- so the same false "moved" marks came back each day and the judge cleared them again (Art & Heritage
-- Place, Golden Hour Wellness's "109 W Ash St, Suite B"). For an Event that isn't a game, two places
-- are now one even with different ids when one text holds the other as whole words, or either text
-- starts with a digit (an address, "1st Ave SE" included). Spots over about 150 m apart are still a
-- move, though apply_judged never writes lat or lng, so that guard rarely has two spots to compare.
-- Games keep 20261120193219's rule.

-- Two place texts read as one: one holds the other as whole words ("house" is not "The Clubhouse"),
-- or either is a street address.
create or replace function private.same_words(a text, b text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce(a ~ '^\s*\d' or b ~ '^\s*\d'
                  or (x <> '' and y <> '' and (position(' ' || x || ' ' in ' ' || y || ' ') > 0
                                               or position(' ' || y || ' ' in ' ' || x || ' ') > 0)), false)
  from (select btrim(regexp_replace(lower(coalesce(a, '')), '[^a-z0-9]+', ' ', 'g')) as x,
               btrim(regexp_replace(lower(coalesce(b, '')), '[^a-z0-9]+', ' ', 'g')) as y) t
$$;

-- Two places, each {location, place_entry_id, lat, lng, game}, are one. Copied from
-- 20261120193219_game_arena_move.sql; the game branch is unchanged.
create or replace function private.same_place(a jsonb, b jsonb)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select case
    when coalesce((a->>'game')::boolean, false) or coalesce((b->>'game')::boolean, false) then
      private.same_venue(a->>'location', b->>'location')
      and not coalesce(111320 * sqrt(((a->>'lat')::float8 - (b->>'lat')::float8) ^ 2
            + (((a->>'lng')::float8 - (b->>'lng')::float8) * cos(radians((a->>'lat')::float8))) ^ 2) > 150, false)
    when (a->>'place_entry_id' is null or b->>'place_entry_id' is null)
     and (a->>'lat' is null or b->>'lat' is null) then
      private.same_place(a->>'location', b->>'location') or private.same_words(a->>'location', b->>'location')
    else (not coalesce(a->>'place_entry_id' <> b->>'place_entry_id', false)
          or private.same_words(a->>'location', b->>'location'))
     and not coalesce(111320 * sqrt(((a->>'lat')::float8 - (b->>'lat')::float8) ^ 2
           + (((a->>'lng')::float8 - (b->>'lng')::float8) * cos(radians((a->>'lat')::float8))) ^ 2) > 150, false)
  end
$$;

-- The rule's own cases, from the marks that kept coming back.
do $$
begin
  assert private.same_place(
    '{"location": "Saint Benedict''s Art & Heritage Place", "place_entry_id": "art-heritage-place", "lat": 45.56315, "lng": -94.32095}'::jsonb,
    '{"location": "Art & Heritage Place", "place_entry_id": "benedict-of-of-order-sisters-st", "lat": 45.56315, "lng": -94.32095}'::jsonb),
    'Art & Heritage Place under two ids should be one place';
  assert private.same_place('{"location": "109 W Ash St, Suite B"}'::jsonb, '{"location": "Golden Hour Wellness"}'::jsonb),
    'Golden Hour Wellness and its address should be one place';
  assert private.same_place('{"location": "1st Ave SE", "place_entry_id": "joetown"}'::jsonb,
                            '{"location": "Jeanne B''s Tours", "place_entry_id": "jeanne-bs-tours"}'::jsonb),
    'an address starting 1st should read as an address';
  assert not private.same_place(
    '{"location": "Stephen B. Humphrey Theater, Collegeville", "place_entry_id": "sju", "lat": 45.5808, "lng": -94.39328}'::jsonb,
    '{"location": "Saint John''s Abbey, Collegeville", "place_entry_id": "saint-johns-abbey", "lat": 45.5800, "lng": -94.3923}'::jsonb),
    'The Magic of Motown really moved';
  assert not private.same_place('{"location": "house", "place_entry_id": "house"}'::jsonb,
                                '{"location": "The Clubhouse", "place_entry_id": "clubhouse"}'::jsonb),
    '"house" is not "The Clubhouse"';
end $$;

-- Clear the false marks the ids-only rule left on non-games still to come (Jesse's yes 2026-11-28),
-- re-checked under the new rule; a changed day or start keeps its mark. Only the three on that yes:
-- seven Outdoor U, SJU Events from "2850 Abbey Plaza" would clear too and wait for their own yes.
update public.club_events
set moved_at = null, moved_from = null
where id in ('a7b4553e-d62a-43ed-a5bd-bbc56ca8bae3',   -- Unplugged at Alcuin
             '2edb0ef0-60c5-4264-a8d5-fe3cdce9ee2e',   -- Young Alum Social, 13 Second Ave NW
             '500587f3-fe85-45fc-8a05-19c2f6768192')   -- Young Alum Social, The House Food and Tap
  and moved_at is not null and moved_from is not null
  and not coalesce(sport is not null and cardinality(team_ids) = 2, false)
  and event_date >= (now() at time zone 'America/Chicago')::date
  and not private.is_move(moved_from, jsonb_build_object('event_date', event_date, 'start_time', start_time,
        'location', location, 'place_entry_id', place_entry_id, 'lat', lat, 'lng', lng, 'game', false));

-- Wreath Making Workshop went from "Abbey Plaza, Collegeville" to "Saint John's Abbey, Collegeville":
-- Abbey Plaza is the Abbey's street ("2850 Abbey Plaza"), the spot is the same. The words can't tell.
update public.club_events set moved_at = null, moved_from = null
where id = '34008ac4-1bce-4b4e-a181-73a765b2f923' and moved_at is not null;
