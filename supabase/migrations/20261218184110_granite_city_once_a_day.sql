-- BP app town-feed 95: the Granite City Showcase showed twice a day to a Cathedral follower on Dec 30 and 31: Cathedral's
-- own Bound calendar ("Granite City Hockey Showcase", 10 AM) and the league ("Granite City Showcase: Boys Hockey",
-- 9 AM). Kept: Cathedral's own copies (445c7964, 65405160), with the fuller About that names the day's games and the
-- team ("Hockey, Boys") a follower of Cathedral boys hockey matches. Out: the league's copies. Dec 29 already shows one
-- (the league's; Cathedral's own varsity copy was out before). The writer joins such a pair from now on (same change).
-- Jesse's standing yes for doubled Events; nobody is Going, and neither has a like, comment or chat.
update public.club_events
set status = 'rejected', review_reason = 'other'
where id in ('2e964ee7-2a73-4511-becc-d434aaa1671a', '446af597-5392-4e16-9654-1fe724730ed4')
  and status = 'approved';
