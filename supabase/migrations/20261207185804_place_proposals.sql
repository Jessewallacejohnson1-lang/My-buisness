-- An owner asks for their Place or Organizer page to be added (BP app docs/plans/business-accounts, ticket 05; Jesse's
-- yes 2026-12-07 to https://claude.ai/artifact/6TW6YaLkJdbA1g7hNt2Wjk). The request waits here; an agent carries it into
-- the source registry as a proposed entry with `proposal: <id>` (sources/README.md), and only Jesse's yes publishes it.
-- Once its page is live, `place_rows.py --apply` (or the Organizer page's own migration) calls decide_proposal, which
-- makes the owner's Claim, waiting for Jesse's Approve like any Claim without the email code.
--
--   propose_place(...)  the owner's request: one open an account, 13 or older, not while running a Place.
--   decide_proposal(...) the agent's answer, service role only: 'linked' to a live Place or page, or 'declined'.

create table public.place_proposals (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references auth.users on delete cascade,
  town        text not null,                              -- the app's Town.slug
  kind        text not null check (kind in ('place', 'page')),  -- page: an Organizer's (ticket 08)
  name        text not null,
  address     text,
  website     text,                                       -- as typed: the agent checks it
  state       text not null default 'open' check (state in ('open', 'linked', 'declined')),
  target      text,                                       -- the Place's entry id or the page's id, once linked
  note        text,                                       -- why it was declined
  created_at  timestamptz not null default now(),
  decided_at  timestamptz
);

-- The cap: one open request an account.
create unique index place_proposals_one_open on public.place_proposals (user_id) where state = 'open';

revoke all on public.place_proposals from anon, authenticated;
grant select on public.place_proposals to authenticated;
alter table public.place_proposals enable row level security;
create policy "own proposals, and Jesse reads all" on public.place_proposals for select to authenticated
  using (user_id = auth.uid() or public.is_admin());

create or replace function public.propose_place(p_town text, p_kind text, p_name text, p_address text default null,
                                                p_website text default null)
returns uuid
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  v_name text := nullif(btrim(p_name), '');
  v_address text := nullif(btrim(p_address), '');
  v_id uuid;
begin
  perform private.check_claimer();
  if p_kind not in ('place', 'page') then raise exception 'proposal_bad_kind'; end if;
  if v_name is null or length(v_name) < 2 or length(v_name) > 80 then raise exception 'proposal_bad_name'; end if;
  if p_kind = 'place' and v_address is null then raise exception 'proposal_needs_address'; end if;
  if exists (select 1 from public.place_claims c where c.user_id = auth.uid() and c.state = 'linked') then
    raise exception 'claim_one_place';
  end if;
  if exists (select 1 from public.place_proposals p where p.user_id = auth.uid() and p.state = 'open') then
    raise exception 'proposal_open';
  end if;
  if exists (select 1 from public.place_claims c where c.user_id = auth.uid() and c.state = 'waiting') then
    raise exception 'proposal_claim_waiting';  -- its Claim would be declined later; Cancel request first
  end if;
  insert into public.place_proposals (user_id, town, kind, name, address, website)
  values (auth.uid(), left(btrim(p_town), 40), p_kind, v_name, left(v_address, 120), left(nullif(btrim(p_website), ''), 200))
  returning id into v_id;
  return v_id;
end;
$$;

-- 'linked': the request's page is live as (p_kind, p_target); its owner gets a waiting Claim on it, unless they hold
-- another Claim, already run something, were turned down there, or someone runs it: then it is declined with that note.
-- 'declined': Jesse said no (p_note says why). A request no longer open is left as it is, so calling twice is safe.
-- Returns the request's state after.
create or replace function public.decide_proposal(p_id uuid, p_state text, p_kind text default null,
                                                  p_target text default null, p_note text default null)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  r public.place_proposals;
  v_why text;
begin
  select * into r from public.place_proposals where id = p_id for update;
  if r.id is null then raise exception 'proposal_none'; end if;
  if r.state <> 'open' then return r.state; end if;
  if p_state = 'declined' then
    update public.place_proposals set state = 'declined', note = p_note, decided_at = now() where id = p_id;
    return 'declined';
  end if;
  if p_state <> 'linked' or p_kind not in ('place', 'page') or p_target is null then
    raise exception 'proposal_bad_decision';
  end if;
  if p_kind = 'place' and not exists (select 1 from public.places p where p.entry_id = p_target and p.closed_at is null) then
    raise exception 'claim_no_place';
  end if;
  if p_kind = 'page' and not exists (select 1 from public.town_pages g where g.id::text = p_target and g.organizer) then
    raise exception 'claim_no_page';
  end if;
  v_why := case
    when exists (select 1 from public.place_claims c where c.kind = p_kind and c.target = p_target and c.state = 'linked')
      then 'someone runs it'
    when exists (select 1 from public.place_claims c where c.user_id = r.user_id and c.state = 'linked')
      then 'the owner runs another page'
    when exists (select 1 from public.place_claims c where c.user_id = r.user_id and c.kind = p_kind
                 and c.target = p_target and c.state in ('turned_down', 'removed'))
      then 'the owner was turned down there'
    when exists (select 1 from public.place_claims c where c.user_id = r.user_id and c.state = 'waiting')
      then 'the owner has another Claim waiting'
  end;
  if v_why is not null then
    update public.place_proposals set state = 'declined', target = p_target, note = v_why, decided_at = now()
    where id = p_id;
    return 'declined';
  end if;
  insert into public.place_claims (user_id, kind, target, typed) values (r.user_id, p_kind, p_target, r.name);
  update public.place_proposals set state = 'linked', target = p_target, decided_at = now() where id = p_id;
  return 'linked';
end;
$$;

revoke execute on function public.propose_place(text, text, text, text, text),
  public.decide_proposal(uuid, text, text, text, text) from public, anon, authenticated;
grant execute on function public.propose_place(text, text, text, text, text) to authenticated;
grant execute on function public.decide_proposal(uuid, text, text, text, text) to service_role;
