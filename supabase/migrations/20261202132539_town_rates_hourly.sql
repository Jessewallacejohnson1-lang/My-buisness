-- The Town's rates rebuild hourly, not every 10 minutes (BP app docs/plans/feed-learns, ticket 19; Jesse's yes,
-- 2026-12-02). The rebuild reads every person's 60 days of taps: 7 s at 10,000 people and 5 to 8 minutes at 50,000 on
-- this Mac, so on live's Micro compute the 10-minute runs would follow each other with no gap. A Town rate moves
-- slowly; a person's own taps still count at their next open. At five past the hour, between feed-item-stats' 10-minute runs.
-- cron.schedule with a name already in use changes that job in place.
--
-- Roll back: select cron.schedule('town-key-rates', '*/10 * * * *', $$refresh materialized view concurrently private.town_key_rates$$);
select cron.schedule('town-key-rates', '5 * * * *', $$refresh materialized view concurrently private.town_key_rates$$);
