-- Two addresses are compared in words (BP app docs/plans/watch-every-place, ticket 58; Jesse's yes
-- 2026-11-29). Ticket 57 read any text starting with a digit as the same place as anything, so a real move
-- from "100 Main St" to "500 College Ave" told nobody. An address now matches a name only; two addresses
-- match when one holds the other as whole words ("109 W Ash St" and "109 W Ash St, Suite B").

-- Copied from 20261129043331_same_place_two_names.sql, with the digit rule for one side only.
create or replace function private.same_words(a text, b text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select coalesce((a ~ '^\s*\d') <> (b ~ '^\s*\d')
                  or (x <> '' and y <> '' and (position(' ' || x || ' ' in ' ' || y || ' ') > 0
                                               or position(' ' || y || ' ' in ' ' || x || ' ') > 0)), false)
  from (select btrim(regexp_replace(lower(coalesce(a, '')), '[^a-z0-9]+', ' ', 'g')) as x,
               btrim(regexp_replace(lower(coalesce(b, '')), '[^a-z0-9]+', ' ', 'g')) as y) t
$$;

do $$
begin
  assert private.same_place('{"location": "109 W Ash St, Suite B"}'::jsonb, '{"location": "Golden Hour Wellness"}'::jsonb),
    'an address against a name is still one place';
  assert private.same_place('{"location": "109 W Ash St", "place_entry_id": "a"}'::jsonb,
                            '{"location": "109 W Ash St, Suite B", "place_entry_id": "b"}'::jsonb),
    'one address inside the other is one place';
  assert not private.same_place('{"location": "100 Main St", "place_entry_id": "a"}'::jsonb,
                                '{"location": "500 College Ave", "place_entry_id": "b"}'::jsonb),
    'two other addresses are a move';
end $$;

-- The seven Outdoor U, SJU Events whose old place was "2850 Abbey Plaza", Saint John's street address,
-- same day and start, 0 Going (Jesse's yes 2026-11-29). Re-checked, so one that really moved keeps its mark.
update public.club_events
set moved_at = null, moved_from = null
where id in ('e187b6da-e4fe-4480-a4c4-956acbdefdf8', 'dc010930-924e-42e0-b8a4-b86cf4a9f917',  -- Christmas Wreath Making
             '5c2954b1-9e04-4e21-8f22-543c517b9a79', '69cbce4d-b5e2-478d-83f8-cd17eeb466e7',  -- Christmas Wreath Making
             '47f6f6cb-4e7e-4cc9-a7da-6ba8a16b5659',   -- Banff Mountain Film Festival
             '0437dd8a-0bc7-4622-972c-c2e078b3ad49',   -- Animal Tracking
             'edc733ad-2e32-4001-a28d-5090bc6e7ee5')   -- The Owl Hoot
  and moved_at is not null and moved_from is not null
  and not coalesce(sport is not null and cardinality(team_ids) = 2, false)
  and not private.is_move(moved_from, jsonb_build_object('event_date', event_date, 'start_time', start_time,
        'location', location, 'place_entry_id', place_entry_id, 'lat', lat, 'lng', lng, 'game', false));
