-- Where a Place's Claim stands, as one account sees it (BP app docs/plans/business-accounts, ticket 03). A Place page
-- shows its owner "Waiting for approval" or Post, shows "Is this your business?" only while nobody runs the Place, and
-- knows whether the email code can be offered. place_claims shows an account its own rows only, and own_domain is
-- private, so the page asks here. It never says who runs a Place.
--
--   state         'linked'  you run it          'waiting'  your Claim on it waits for Jesse
--                 'taken'   someone else runs it  'open'   nobody does
--                 'young'   nobody does, but you are under 18 or have no birthday on file, so you can't claim it (an
--                           Owner is 18 or older, Jesse 2026-11-20): the page asks nothing
--   email_domain  the Place's own website domain, where a code can go; null for a shared one (Wix, a chain, Facebook)

create or replace function public.place_claim_state(p_entry text)
returns table (state text, email_domain text)
language sql
stable
security definer
set search_path = ''
as $$
  select case
           when exists (select 1 from public.place_claims c where c.kind = 'place' and c.target = p_entry
                        and c.user_id = auth.uid() and c.state = 'linked') then 'linked'
           when exists (select 1 from public.place_claims c where c.kind = 'place' and c.target = p_entry
                        and c.user_id = auth.uid() and c.state = 'waiting') then 'waiting'
           when exists (select 1 from public.place_claims c where c.kind = 'place' and c.target = p_entry
                        and c.state = 'linked') then 'taken'
           when not exists (select 1 from public.town_profiles t where t.user_id = auth.uid()
                            and t.birthday <= current_date - interval '18 years') then 'young'
           else 'open'
         end,
         private.own_domain(p_entry)
$$;

revoke execute on function public.place_claim_state(text) from public, anon;
grant execute on function public.place_claim_state(text) to authenticated;
