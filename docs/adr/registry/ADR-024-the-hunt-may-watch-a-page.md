# ADR-024 — The Hunt may set a page live, when two agents agree

**Status:** Accepted
**Date:** 2026-12-29
**Decided by:** Jesse. Asked "Do I build the automatic search, and let it add Events and new pages to watch without
asking you each time?", he answered "yes to spec" (BP app `docs/plans/watch-every-place/issues/75-the-hunt-for-what-we-lack.md`).
Those three words are all he said: the conditions and limits below are that spec's, the agent's default; "the found Event
among them" and "one a site" were added by the agent when it was built.
**Narrows:** [ADR-008](ADR-008-status-lifecycle-and-who-sets-it.md) (only Jesse sets `active`),
[ADR-010](ADR-010-completeness-is-the-goal.md) (an entry that publishes is promoted by Jesse, one at a time),
[ADR-011](ADR-011-tiers-and-cadences.md) (a `watched` entry is promoted per entry by Jesse) and
[ADR-022](ADR-022-every-place-with-a-website-is-watched.md) (Jesse approves the pages in one batch). Each stands in every
other case.

## Context

The Hunt is the nightly search for Events the app lacks (BP app's `hunt` skill). Its first night found a talk at Saint Ben's
and two plays at Saint John's Prep, each on its host's own page. We knew both hosts and read neither page. An Event added
by hand from such a page repairs one night. The next Event there is missed again unless the page is read every morning.

ADR-008 kept that step for Jesse because a page an agent found could start publishing with nobody having looked at it. The
Hunt comes to a page the other way round: an Event on it has just been read and proved by two agents.

## Decision

**In force only while Jesse has the Hunt's nights turned on** (BP app's `.claude/skills/hunt/nightly.json`, made on his own yes, which
also covers pushing these page commits to `main` with nobody awake). Until then, and while anything holds the Hunt, he is asked for
each page.

**The Hunt, and no other agent, may add a page to an entry's watched pages without asking, when all of these hold:**

1. The page is the host's own, and the entry is that host's.
2. robots.txt allows it, and our polite fetcher gets its words, the found Event among them. No Firecrawl, no Apify.
3. It lists more than the one Event, or it is where the host puts its next ones.
4. Two agents, neither told of the other, both say so for 1 and 3 (Two-checks, rule `both`). A split waits for Jesse.

**Its limits:** at most 2 pages a night, one a site. Never a Facebook or Instagram page (ADR-020 and its paid list stand), a
ticket site or another calendar.
The entry is in the registry and `active` already: a `listed` one becomes `watched` with the page, as in ADR-022. The Hunt
makes no entry, and brings back no `proposed`, `paused` or `retired` one. A host with no entry gets it first from the Town
data loop's host page step (Jesse, 2026-12-28).

**Every such page says who added it:** its source carries `added_by: agent:hunt <day>`, and it is a commit of its own.

**Undo:** `git revert` of that commit sets the page back to not watched. The Hunt does not add it again: its row in the
Ledger is `undone`, and only Jesse's word opens it.

## Consequences

- The first two pages (Saint John's Prep's theatre page and the Literary Arts Institute's events page) were found before the
  nights were on: they wait for Jesse's yes to the merge that brings this ADR.
- After that a page can start publishing with no yes from Jesse for that page. He sees it in the morning report, after.
- A page's first morning still only saves its starting copy (ADR-022), so the Hunt adds the Events already on it that night.
- `grep 'agent:hunt' sources/*.md` lists every page set live this way.
- The checks are in BP app's `.claude/skills/hunt/scripts/repair.py`, with a case for each condition and limit.
