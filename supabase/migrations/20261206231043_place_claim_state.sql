-- Where a Place's Claim stands, as one account sees it, and the Organizer pages the setup's Find lists (BP app
-- docs/plans/business-accounts, ticket 03). A Place page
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

-- The business setup's Find, for Organizers too (business-accounts 03 and 08; Jesse 2026-12-06: "if it matches with
-- one we have already created we ask is this your buisness showing them there pfp and name"): up to five Organizer
-- pages nobody runs, by the name typed, in match_places' shape, so one list shows both. entry_id is the page's id;
-- address is its kind line ("Arts festival"); logo_url its registry logo, else its picture, else its first photo. claim_page takes it on.
create or replace function public.match_pages(p_town text, p_name text)
returns table (entry_id text, name text, address text, logo_url text, email_domain text, phone_match boolean,
               page boolean)
language sql
stable
security definer
set search_path = ''
as $$
  with typed as (
    select private.name_key(p_name) as t
  ), scored as (
    select g.id, g.name, g.kind, g.entry_id, g.picture,
           extensions.word_similarity(typed.t, private.name_key(g.name))
             + extensions.similarity(typed.t, private.name_key(g.name)) as score
    from typed, public.town_pages g
    where g.town = p_town and g.organizer and typed.t <> ''
      and not exists (select 1 from public.place_claims c
                      where c.kind = 'page' and c.target = g.id::text and c.state = 'linked')
  )
  select s.id::text, s.name, s.kind,
         coalesce((select ph.url from public.place_photos ph
                   where ph.entry_id = s.entry_id and ph.status = 'live' and ph.kind = 'logo'
                   order by ph.position limit 1), s.picture,
                  (select ph.url from public.place_photos ph
                   where ph.entry_id = s.entry_id and ph.status = 'live' and ph.kind = 'photo'
                   order by ph.position limit 1)),
         private.claim_domain('page', s.id::text), false, true
  from scored s
  where s.score >= 0.6
  order by s.score desc, s.name
  limit 5
$$;

revoke execute on function public.match_pages(text, text) from public, anon;
grant execute on function public.match_pages(text, text) to authenticated;
