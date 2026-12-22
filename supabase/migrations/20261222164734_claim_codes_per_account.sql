-- Business setup code emails: at most 5 per account in 24 hours, whatever the Claim (BP app onboarding-fixes 12;
-- Jesse's yes 2026-12-22). A new Claim deletes the old waiting one and its count of 5 codes went with it, so one
-- account could switch between two places and keep sending. Each send is now kept per account, outside the Claim.
-- The app already reads claim_code_limit as "the Claim waits for Jesse".

create table private.claim_code_sends (
  user_id uuid not null references auth.users on delete cascade,
  sent_at timestamptz not null default now()
);
create index claim_code_sends_user on private.claim_code_sends (user_id, sent_at);
revoke all on private.claim_code_sends from public, anon, authenticated;

-- 20261206174602_organizers.sql's, with the per-account count.
create or replace function public.send_claim_code(p_local text)
returns text
language plpgsql
volatile
security definer
set search_path = ''
as $$
declare
  c public.place_claims;
  v_domain text;
  v_email text;
  v_code text;
begin
  select * into c from public.place_claims where user_id = auth.uid() and state = 'waiting' for update;
  if c.id is null then raise exception 'claim_none_waiting'; end if;
  v_domain := private.claim_domain(c.kind, c.target);
  if v_domain is null then raise exception 'claim_shared_domain'; end if;
  if coalesce(p_local, '') !~ '^[A-Za-z0-9._%+-]{1,64}$' then raise exception 'claim_bad_email'; end if;
  if (select k.sent from private.claim_codes k where k.claim_id = c.id) >= 5 then raise exception 'claim_code_limit'; end if;
  -- Five a day per account (the waiting Claim's row lock above keeps one account's sends in line).
  delete from private.claim_code_sends s where s.user_id = c.user_id and s.sent_at < now() - interval '24 hours';
  if (select count(*) from private.claim_code_sends s where s.user_id = c.user_id) >= 5 then
    raise exception 'claim_code_limit';
  end if;
  insert into private.claim_code_sends (user_id) values (c.user_id);
  v_email := lower(p_local) || '@' || v_domain;
  -- Six digits from gen_random_uuid's random bits (the server's strong random).
  v_code := lpad(((('x' || left(replace(gen_random_uuid()::text, '-', ''), 8))::bit(32)::bigint) % 1000000)::text, 6, '0');
  insert into private.claim_codes as k (claim_id, email, code_hash, expires_at)
  values (c.id, v_email, encode(sha256(convert_to(c.id::text || v_code, 'UTF8')), 'hex'), now() + interval '15 minutes')
  on conflict (claim_id) do update
    set email = excluded.email, code_hash = excluded.code_hash, expires_at = excluded.expires_at, tries = 0,
        sent = k.sent + 1;
  perform private.send_code_email(v_email, v_code,
    case c.kind when 'place' then (select p.name from public.places p where p.entry_id = c.target)
                else (select g.name from public.town_pages g where g.id::text = c.target) end);
  return v_email;
end;
$$;
