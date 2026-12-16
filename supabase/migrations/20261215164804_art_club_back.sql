-- Cathedral High School's Art Club back on (BP app backlog 60; Jesse, 2026-12-15, "yes all three"). The feed judge
-- took both out as "not open to all neighbours", but both are followers_only: a school club's meeting reaches the
-- school's followers (Jesse, 2026-11-05). Puts back what feed_judgments.was holds (status approved; review_reason
-- was empty, as on Cathedral's 8 live Art Club rows). Judgments 932 (Dec 16) and 586 (Mar 3).
update public.club_events set status = 'approved', review_reason = null
where id in ('3696e038-d8cb-4bf2-9382-1232586c4bf0', 'dd05f3ba-33ad-45bf-8c4f-4ef508217b78')
  and status = 'rejected' and followers_only;
