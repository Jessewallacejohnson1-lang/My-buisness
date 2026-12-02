-- Bound lists the Dec 3 Detroit Mountain Nordic Skiing Invite (one meet, one Bound id) on both Apollo's and Cathedral's
-- calendars, and since Nov 12 it has had two cards, both for Apollo's team. The newer copy is taken out; the Cathedral
-- copy d9d4b6e7 stays (standing yes on doubles; found in the Dec 1 due checks).

update public.club_events set status = 'rejected', review_reason = 'other'
  where id = '4eb358cc-c506-4f91-923e-ddafb9b8fe27'; -- Detroit Mountain Nordic Skiing Invite (Apollo); kept d9d4b6e7
