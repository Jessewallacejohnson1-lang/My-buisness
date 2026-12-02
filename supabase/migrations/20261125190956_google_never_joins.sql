-- Continue with Google (BP app onboarding 39): a Google sign-in never joins an account that is already there.
--
-- Supabase joins a Google sign-in to any account with its email, keeps that account's password, and has no setting to
-- stop it (GoTrue's external.go, read 2026-11-24). Email sign-ups here skip the email check, so a stranger could sign
-- up first with someone's Gmail and a password of their own, and share the account that person's Google opens later.
-- Jesse, 2026-11-25: the two never join; the app says to log in instead. A sign-in with any provider but email and
-- phone may only be an account's first way in. PT409 reaches the app as a 409, and GoTrue rolls the whole sign-in back.
create function private.google_never_joins()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if exists (select from auth.identities where user_id = new.user_id)
     or exists (select from auth.users where id = new.user_id and encrypted_password <> '') then
    raise exception 'An account has this email already' using errcode = 'PT409';
  end if;
  return new;
end;
$$;
revoke execute on function private.google_never_joins() from public, anon, authenticated;

create trigger google_never_joins
  before insert on auth.identities
  for each row
  when (new.provider not in ('email', 'phone'))
  execute function private.google_never_joins();
