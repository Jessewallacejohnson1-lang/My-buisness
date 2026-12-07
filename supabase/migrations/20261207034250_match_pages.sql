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
