-- An Add your business request's answer reaches its owner (BP app docs/plans/business-accounts, ticket 21; Jesse's yes
-- to each live database change, 2026-12-15). The turned-down request's bell row needs no change here: the owner reads
-- their own declined request and its note (place_proposals' select policy) as the app reads a turned-down Claim.
--
--   propose_place  a second Send while the open request was never read by the AI check (the first Send's answer was
--                  lost) sends that request again, with what was typed now, so the app runs its one check on it, in
--                  place of 'proposal_open'. A request the check read still answers 'proposal_open'.
--   start_claim    claim_place and claim_page refuse while the same owner has a request open
--                  ('claim_proposal_open'), so You never shows a Claim and a request at once.
--
-- Both are copied from the live functions (20261208043615_place_proposal_category.sql, 20261206174602_organizers.sql)
-- with only those lines added. Roll back: apply those two definitions again.

create or replace function public.propose_place(p_town text, p_kind text, p_name text, p_address text default null,
                                                p_website text default null, p_instagram text default null,
                                                p_facebook text default null, p_category text default null,
                                                p_show_street boolean default true)
returns uuid
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_name text := nullif(btrim(p_name), '');
  v_address text := nullif(btrim(p_address), '');
  v_open public.place_proposals;
  v_id uuid;
begin
  perform private.check_claimer();
  if p_kind not in ('place', 'page') then raise exception 'proposal_bad_kind'; end if;
  if v_name is null or length(v_name) < 2 or length(v_name) > 80 then raise exception 'proposal_bad_name'; end if;
  if p_kind = 'place' and v_address is null then raise exception 'proposal_needs_address'; end if;
  if exists (select 1 from public.place_claims c where c.user_id = auth.uid() and c.state = 'linked') then
    raise exception 'claim_one_place';
  end if;
  -- Locked, so the AI check's claim_ask can't read it halfway through this Send.
  select * into v_open from public.place_proposals p where p.user_id = auth.uid() and p.state = 'open' for update;
  if v_open.id is not null and v_open.checked_at is not null then
    raise exception 'proposal_open';
  end if;
  -- Each Send costs two AI readings: five a day, as a post's cap. Sending a never-read request again adds no row.
  if v_open.id is null and (select count(*) from public.place_proposals p
      where p.user_id = auth.uid() and p.created_at > now() - interval '1 day') >= 5 then
    raise exception 'proposal_limit';
  end if;
  if exists (select 1 from public.place_claims c where c.user_id = auth.uid() and c.state = 'waiting') then
    raise exception 'proposal_claim_waiting';
  end if;
  -- Already here: no second page; the app opens its Claim (Jesse's yes, 2026-12-07).
  if private.same_name(btrim(p_town), v_name) is not null then raise exception 'proposal_exists'; end if;
  if v_open.id is not null then
    update public.place_proposals
    set town = left(btrim(p_town), 40), kind = p_kind, name = v_name, address = left(v_address, 120),
        website = left(nullif(btrim(p_website), ''), 200), instagram = left(nullif(btrim(p_instagram), ''), 200),
        facebook = left(nullif(btrim(p_facebook), ''), 200),
        category = case when p_kind = 'place' and p_category ~ '^[a-z_]{2,60}$' then p_category end,
        show_street = p_kind <> 'place' or coalesce(p_show_street, true)
    where id = v_open.id;
    return v_open.id;
  end if;
  insert into public.place_proposals (user_id, town, kind, name, address, website, instagram, facebook, category,
                                      show_street)
  values (auth.uid(), left(btrim(p_town), 40), p_kind, v_name, left(v_address, 120),
          left(nullif(btrim(p_website), ''), 200), left(nullif(btrim(p_instagram), ''), 200),
          left(nullif(btrim(p_facebook), ''), 200),
          case when p_kind = 'place' and p_category ~ '^[a-z_]{2,60}$' then p_category end,
          p_kind <> 'place' or coalesce(p_show_street, true))
  returning id into v_id;
  return v_id;
end;
$$;

create or replace function private.start_claim(p_kind text, p_target text, p_typed text, p_phone_match boolean)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
begin
  if exists (select 1 from public.place_claims c where c.user_id = me and c.kind = p_kind and c.target = p_target
             and c.state in ('turned_down', 'removed')) then
    raise exception 'claim_turned_down';
  end if;
  if exists (select 1 from public.place_claims c where c.kind = p_kind and c.target = p_target and c.state = 'linked') then
    raise exception 'claim_taken';
  end if;
  if exists (select 1 from public.place_claims c where c.user_id = me and c.state = 'linked') then
    raise exception 'claim_one_place';
  end if;
  -- One thing waiting at a time: an open Add your business request first (business-accounts 21).
  if exists (select 1 from public.place_proposals p where p.user_id = me and p.state = 'open') then
    raise exception 'claim_proposal_open';
  end if;
  update public.place_claims set typed = coalesce(p_typed, typed)
  where user_id = me and state = 'waiting' and kind = p_kind and target = p_target;
  if found then return 'waiting'; end if;
  delete from public.place_claims where user_id = me and state = 'waiting';
  insert into public.place_claims (user_id, kind, target, typed, phone_match)
  values (me, p_kind, p_target, p_typed, p_phone_match);
  return 'waiting';
end;
$$;
