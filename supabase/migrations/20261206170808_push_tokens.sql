-- Push reaches the phone (BP app docs/plans/notifications, ticket 02). Each iPhone that said yes to Apple's ask has a
-- device token; the app keeps it here as the signed-in account's, with whether Apple gave it to a development build
-- (Apple's sandbox host) or a TestFlight or App Store build. The `send-push` Edge Function reads them with the service
-- key, deletes the ones Apple calls dead, and counts every send in private.push_sends for the morning report.
--
--   push_tokens                 one row per phone; a person reads only their own, and writes only through the two
--                               functions below. Goes with the account (Delete account, "Come back when you're 13").
--   register_push_token(t, s)   the app's, at each launch and each sign-in: the phone's token is this account's now,
--                               even when another account on this phone had it before.
--   forget_push_token(t)        the app's, at Log out: this phone stops getting this account's alerts.
--   private.push_sends          one row per send: whose, what kind, how many phones, how many Apple took.
--   count_push_send(...)        the sender's (service key only) way to add that row.
--
-- Roll back: drop function public.count_push_send(uuid, text, int, int), public.forget_push_token(text),
-- public.register_push_token(text, boolean); drop table private.push_sends, public.push_tokens.

create table public.push_tokens (
  -- Apple's token as hex: 32 bytes today, and Apple says it may grow.
  token text primary key check (token ~ '^[0-9a-f]+$' and length(token) between 64 and 400),
  user_id uuid not null references auth.users (id) on delete cascade,
  sandbox boolean not null,
  updated_at timestamptz not null default now()
);
create index push_tokens_user_idx on public.push_tokens (user_id);
alter table public.push_tokens enable row level security;
revoke all on public.push_tokens from anon, authenticated;
grant select on public.push_tokens to authenticated;
create policy push_tokens_own on public.push_tokens for select to authenticated
  using (user_id = (select auth.uid()));

create or replace function public.register_push_token(p_token text, p_sandbox boolean)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.push_tokens (token, user_id, sandbox)
  select lower(p_token), auth.uid(), p_sandbox
  where auth.uid() is not null
  on conflict (token) do update
    set user_id = excluded.user_id, sandbox = excluded.sandbox, updated_at = now()
$$;
revoke execute on function public.register_push_token(text, boolean) from public, anon;
grant execute on function public.register_push_token(text, boolean) to authenticated;

create or replace function public.forget_push_token(p_token text)
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.push_tokens where token = lower(p_token) and user_id = auth.uid()
$$;
revoke execute on function public.forget_push_token(text) from public, anon;
grant execute on function public.forget_push_token(text) to authenticated;

create table private.push_sends (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users (id) on delete cascade,
  kind text not null,
  sent_at timestamptz not null default now(),
  tokens int not null,
  delivered int not null
);
create index push_sends_sent_at_idx on private.push_sends (sent_at);
revoke all on private.push_sends from public, anon, authenticated;

create or replace function public.count_push_send(p_user uuid, p_kind text, p_tokens int, p_delivered int)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into private.push_sends (user_id, kind, tokens, delivered) values (p_user, p_kind, p_tokens, p_delivered)
$$;
revoke execute on function public.count_push_send(uuid, text, int, int) from public, anon, authenticated;
grant execute on function public.count_push_send(uuid, text, int, int) to service_role;
