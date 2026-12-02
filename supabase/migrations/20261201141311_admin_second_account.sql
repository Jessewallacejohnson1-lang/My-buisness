-- Jesse's second account is admin too (BP app docs/plans/feed-learns, ticket 07; Jesse, 2026-12-01: "yes"). The account
-- on his phone since 2026-11-19 carries the flag, so the graph page's "your cards" reads his real use and his own taps
-- stay out of the Town's importance signals, as importance_signals means. His first account (admin_by_account) keeps
-- the flag: its taps up to 2026-11-17 stay out as well. By id: an id unlocks nothing. It reaches his token at its next
-- refresh, within the hour.
--
-- Roll back: update auth.users set raw_app_meta_data = raw_app_meta_data - 'admin'
-- where id = 'e719105f-55ba-4115-81c5-8052e96983ef';

update auth.users set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"admin": true}'::jsonb
where id = 'e719105f-55ba-4115-81c5-8052e96983ef';
