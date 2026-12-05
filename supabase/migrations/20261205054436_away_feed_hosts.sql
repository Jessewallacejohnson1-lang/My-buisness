-- An away game's stats file is on the home school's site (csssaints.com for CSB at St. Scholastica), so the feed
-- check takes any site's /api/livestats file, as live-scores' fileOf does (BP app game-card 44, Jesse 2026-12-04).
-- The gobennies/gojohnnies-only check refused that link, and each refused save emptied every game's feeds for the
-- run (SJU's own reads stopped 2026-12-04, 7:30 PM).
alter table private.live_feeds drop constraint live_feeds_url_check;
alter table private.live_feeds add constraint live_feeds_url_check
  check (url ~ '^https://[a-z0-9.-]+/api/livestats\?game_id=\d+$');
