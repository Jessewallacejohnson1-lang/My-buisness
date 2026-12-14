-- Take-out, 2026-12-13 (BP app backlog 49; learning-loops ledger 17, game|doubled|sauk-rapids-rice). Jesse saw the
-- list and said yes, 2026-12-13. Each pair is one game under one Bound id, read from two schools' calendars before
-- 3bc3f90d (2026-12-09) made one Bound game one Event. Each game was checked against its Bound page that day. The copy
-- kept has Bound's place; on a tie, the older copy. Nobody was Going to any of them.

update public.club_events set status = 'rejected', review_reason = 'other' where id in (
  'aaa0ab26-56bc-4108-92d6-bb285a95eefc', -- Dec 14 girls 8th, SRR at South JH Upper. Kept 95b881dd.
  '3411d7cc-27df-4ee7-a3f6-967abe8500f4', -- Dec 14 girls 7th, SRR at South JH Lower. Kept a71b875a.
  '203614c0-04ea-4359-9670-3217681b0bb3', -- Dec 15 Detroit Lakes Nordic Invite, no About. Kept 50242936 (Maplelag Resort, as Bound says).
  '08d50268-e6da-4352-af45-9090f4ef3e4a', -- Dec 18 girls JV vs Detroit Lakes at Tech. Bound: Apollo High School Gym. Kept 752b2ecc.
  '59903356-427b-4f6d-92c9-d5030af0e40b', -- Dec 18 girls C-squad vs Detroit Lakes at Tech. Bound: Apollo. Kept ac188d29.
  '65d3fa93-4c93-4da7-aed6-790b80dd2246', -- Dec 22 boys C-squad at ROCORI Middle School. Bound: Cold Spring Elementary CSE Gym. Kept 28fcd6be.
  'b1052b91-9409-4251-b80b-dc5ce6d71903', -- Dec 22 boys C2-squad at ROCORI Middle School. Bound: Cold Spring Elementary. Kept 59797d30.
  '31c6d957-8093-48a4-b898-49826385c290', -- Jan 5 9th grade dual wrestling, Big Lake. Kept 7bbc34a2.
  '138b9422-36cb-4d79-b8c7-1f3f5dcff415', -- Jan 14 boys 7th, SRR at North JH. Kept 028444df.
  'a033f357-a7b3-46f0-a164-c50c15eeecc6', -- Jan 21 boys, Kennedy at South JH. Kept e78f0d01.
  '6e76dab5-7947-45bf-8f46-8e9a38e6d4c6', -- Jan 23 9th grade wrestling qualifier, Kimball. Kept ad747e95.
  '6cd9fb98-7852-4811-9c4a-186c877fde41', -- Feb 1 boys 8th, SRR at South JH. Kept eb0d234b.
  '218be928-487d-4a69-954b-7084ff0e5054', -- Feb 9 boys 8th, SRR at North JH. Kept 5c1fe6f7.
  'd45a11f4-6b53-4041-b0c0-1c79b877189c', -- Feb 16 boys, Kennedy at North JH. Kept 00497763.
  '3b32447f-855c-4b0c-84a6-a1e6d3e35cfd'  -- Feb 24 boys 7th, SRR at South JH. Kept e47c85d1.
);

-- Bound lists the Dec 15 Detroit Lakes Nordic Invite as Cancelled: the app shows the Canceled tag.
update public.club_events set cancelled_at = now()
where id = '50242936-2beb-4da8-828a-1a6ca155d774' and cancelled_at is null;

-- Jan 14 boys 7th, SRR at North JH: Bound says the Lower Gym; both copies said the Upper Gym.
update public.club_events set location = 'North Junior High School Lower Gym'
where id = '028444df-8b5b-49a2-af38-cd8bcba18f5f';
