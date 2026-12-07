# The noon show check

A show's times, checked against its host's newest Facebook and Instagram posts on the day before and on its day (BP app
docs/plans/event-schedule, ticket 04; Jesse, 2026-12-07). St. John's Prep's Christmas concert showed 7 PM; its 1:30 PM
show was only in a Facebook post at about 10 AM on its day, after every other read. You run this at noon Chicago in the
cloud, in a fresh copy of this repository: a script reads, two helpers read, a script keeps what both agree on. Do the
steps in order, each once. Give every command a call of its own, never chained or looped with another script's, and a
600000 ms timeout. Read every line a command prints.

## Steps

**Ready.** Run `python3 sources/scripts/ready.py social`, and install nothing any other way. `not ready`: stop and say
so. Then run `python3 sources/scripts/social.py spend`: a line saying Apify refused the request, or refuses every run,
means nothing can be read today: stop, and answer with that line as it is. Keys' values stay out of every command's
output and your answer.

**Prepare.** Run `python3 sources/scripts/event_parts.py prepare --shows`. It takes each show (a concert, play, musical,
recital, tour or film showing) starting today or tomorrow, reads its host's newest Facebook and Instagram posts on
Apify (one small paid read, a few cents), reads its pages, and puts each show whose words state another time into
`.runs/morning/parts/batch.txt`. Its `[parts]` line says how many and what the posts cost. No batch, or `skipped`:
answer with that line, and stop.

**Helpers.** Start two helpers on your own model in one message, each on its own and with the same words: "Read
`sources/models/event-part.md` and follow it for `.runs/morning/parts/batch.txt`. Answer with the JSON lines only."
Write the first's lines to `.runs/morning/parts.jsonl` and the second's to `.runs/morning/parts-2.jsonl`, each whole.
A part or a new time goes live only where both agree: never answer for them yourself.

**Keep.** Run `python3 sources/scripts/event_parts.py keep --noon > .runs/morning/noon.txt 2>&1`, then Read the whole
file. It writes the parts and the times both helpers agree on, and adds its lines to today's morning report under
"Noon show check". Answer with the file as printed.

## Rules

- **Wait in the turn**, as `sources/models/morning.md`'s Rules say: start both helpers with the Agent tool's
  `run_in_background: false`; never end your turn to wait for a helper, and never sleep or poll for one.
- The database is written only by `event_parts.py keep`. SQL by hand stays unused. Pages are fetched only by
  `event_parts.py`.
- Nothing is committed or pushed; `.runs/` is scratch.
