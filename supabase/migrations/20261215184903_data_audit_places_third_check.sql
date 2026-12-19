-- Data audit, Places: the third check (BP app data-audit 03). Two earlier agent checks disagreed on these two; a third,
-- separate check agreed with one side, so two of three agree (Jesse 2026-12-04: a change goes live when two separate
-- agent checks agree). Neither place has an Event, a follower or a photo. Way back: empty closed_at; set the old name.
begin;

-- St. Joseph Blockhouse is Monument Park's marker: the 1862 blockhouse is gone, and the early-1940s marker for it stands
-- in the park (city facility page). Both Places describe the same park. Its name is now an aka on monument-park.
update public.places set closed_at = now() where closed_at is null and entry_id = 'st-joseph-blockhouse';

-- The name the business uses now: its own site's title, header, text and Facebook say Curtis Group.
update public.places set name = 'Curtis Group' where entry_id = 'curtis-marketing-group' and name = 'Curtis Marketing Group';

commit;
