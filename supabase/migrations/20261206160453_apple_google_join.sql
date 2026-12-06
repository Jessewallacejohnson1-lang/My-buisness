-- Apple and Google find the email account with the same address (BP app onboarding 60).
--
-- google_never_joins refused any Apple or Google sign-in whose email already had an account, because sign-ups confirmed
-- themselves and an email account proved nothing. Sign-ups now prove their email with an emailed code (the auth
-- setting mailer_autoconfirm off, set on Jesse's yes the same day), so GoTrue's own rule is safe (external.go,
-- v2.199.0): a proved account gets the Apple or Google way in joined to it; an unproved one loses its password and
-- other ways in, and Apple's or Google's proof of the email stands. Apply this after the setting, never before.
drop trigger google_never_joins on auth.identities;
drop function private.google_never_joins();
