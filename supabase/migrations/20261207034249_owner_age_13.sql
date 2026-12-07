-- An Owner is 13 or older, not 18 (Jesse, 2026-12-06, business-accounts 03: "allow them be cause this is for the social
-- media any age above 13 can run a page"). 13 is the app's own floor, so anyone with an account may Claim. Only the
-- Claim's age changes: the 18+ and 21+ marks on Events and the Fun & games bars stay as they are.
--
-- check_claimer as 20261206174602_organizers.sql made it, 13 for 18.
-- Who may Claim: a real account, 13 or older (Jesse, 2026-12-06: "any age above 13 can run a page"; it was 18), by the
-- birthday given at sign-up.
create or replace function private.check_claimer()
returns void
language plpgsql
stable
set search_path = ''
as $$
begin
  if auth.uid() is null or not public.is_real_account() then
    raise exception 'claim_needs_account' using errcode = '42501';
  end if;
  if not exists (select 1 from public.town_profiles t
                 where t.user_id = auth.uid() and t.birthday <= current_date - interval '13 years') then
    raise exception 'claim_owner_age';
  end if;
end;
$$;

-- place_claim_state as 20261206231043_place_claim_state.sql made it, 13 for 18: 'young' is now under 13 or no
-- birthday on file.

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
                            and t.birthday <= current_date - interval '13 years') then 'young'
           else 'open'
         end,
         private.own_domain(p_entry)
$$;

revoke execute on function public.place_claim_state(text) from public, anon;
grant execute on function public.place_claim_state(text) to authenticated;
