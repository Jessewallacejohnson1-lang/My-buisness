-- Three logo fixes (BP app logo-cutouts 10): Jesse's yes, 2026-12-27.
-- Anoka-Hennepin: the card still had the blue of the mark its Mustang replaced. Undo: color '#003265', colors '{#003265}'.
update public.teams set color = '#4E2876', colors = '{#4E2876,#050607}' where id = 'anoka-hennepin' and color = '#003265';
-- Dodge County: its own Wildcat badge in place of Kasson-Mantorville's comet, and the badge's blue.
-- Undo: logo-1c24e64864.webp, color '#363C89', colors '{#363C89,#CECED3}'.
update public.teams set logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/dodge-county/logo-77d8a14d51.webp', color = '#021688', colors = '{#021688,#090909}'
  where id = 'dodge-county' and logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/teams/dodge-county/logo-1c24e64864.webp';
-- Lookin Good Tint: its site's stock touch icon, never its logo; the morning doesn't put it back.
-- Undo: search_logo's url logo-e7659bcb.webp, logo_url pin-d6b147a8.png (both in places/st-joseph/lookin-good-tint/).
update public.places set search_logo = null, logo_url = null, logo_refused = array_append(logo_refused,
  'http://lookingoodwindowtint.com/wp-content/uploads/2019/04/apple-touch-icon-144-precomposed.png')
  where entry_id = 'lookin-good-tint' and logo_url = 'https://lxdgwhvqjqmqliobwjpi.supabase.co/storage/v1/object/public/places/st-joseph/lookin-good-tint/pin-d6b147a8.png';
