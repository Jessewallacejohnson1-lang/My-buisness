-- Drop the old host read (BP app docs/plans/codebase-health-3, ticket 22; Jesse's yes, 2026-12-04). Since ticket 10
-- every Event card carries its host (`private.card_host`, in `private.event_cards`), so the app opens a host with no
-- read and nothing calls `event_host`. The Android port still calls it; Jesse put the iPhone first (android-port 13).
--
-- Roll back: 20261204043846_neighbour_fields_and_friends_host.sql's `public.event_host`, with its grants.

drop function public.event_host(uuid);
