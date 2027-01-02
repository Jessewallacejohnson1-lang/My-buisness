-- "Blockparty." is Jesse's own test page, made in the app on 2026-12-27 as a home business. Nothing hangs on it: no Claim,
-- Event, News, Group or photo (read 2027-01-01). Jesse, 2027-01-01, "Yes to all three", to "Is the business page named
-- "Blockparty." your own test page? ... If it is yours, I recommend that I take it out."
-- Undo: set its closed_at back to null.
update public.places set closed_at = now()
where id = '2fcf630e-661d-4a39-96f1-e29f3def026c' and entry_id = 'blockparty-560b' and source = 'owner' and closed_at is null;
