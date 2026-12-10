-- Hides 4 Places that show no sign of running (BP app come-back 04; Jesse, 2026-12-09: "yes to all three", his word
-- is enough to hide one, source-registry "A place closed or moved away"). Each was Unknown in the Dec 4 data audit
-- (BP app docs/plans/data-audit/assets/03-check-list-2026-12-04.md) and come-back 04's agents found nothing newer:
-- BL Grafx (its website has no DNS record since 2024, no page of its own), Greater Minnesota Mentoring Academy (its
-- GiveMN page now shows OneCommunity Alliance in St. Cloud), Lillian Leonard Primary (nothing after its 2017 opening
-- story; its host Little Saints Academy no longer names it), Sisters & Company (nothing after its 2014 opening story).
-- None has an upcoming Event. Undo one: a migration that empties its closed_at and apple_place_id.
update public.places set closed_at = now()
 where closed_at is null
   and id in ('ca3122ba-feee-4c47-9ad0-e37abaff6f9e',   -- BL Grafx
              'dc589a7a-11aa-4f0b-8930-16057d674e7c',   -- Greater Minnesota Mentoring Academy
              '0379d387-8fa8-4262-9cc2-472be0776355',   -- Lillian Leonard Primary
              '81543a4e-cbe0-4ee6-8c2d-0674b3bbe968');  -- Sisters & Company
