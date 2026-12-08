import { createClient } from "npm:@supabase/supabase-js@2"
import { appleJWT, handle } from "./handle.ts"
// Supabase Edge Function: the one sender of push alerts (BP app docs/plans/notifications, tickets 02 and 03). Only the
// server calls it: by hand with the project's secret key, and from the database (private.push, through pg_net) with
// the send-only key, which opens nothing else; what it sends and to which phones is in handle.ts.
// Deploy: supabase functions deploy send-push (config.toml turns the login check off: the secret key isn't a login,
// so it's checked here instead).
// Secrets: APPLE_P8, the Apple key file's text, and APPLE_KEY_ID, its id. One key carries push and Sign in with Apple;
// delete-account reads the same two (BP app onboarding 59). PUSH_SEND_KEY: the send-only key, the same text as Vault's
// `push_send_key`.

// Apple refuses a provider token newer than 20 minutes or older than an hour: one is kept 40 minutes per instance.
const KEEP_MS = 40 * 60 * 1000
let kept = { jwt: '', at: 0 }
const jwt = async () => {
  if (Date.now() - kept.at > KEEP_MS) {
    const p8 = Deno.env.get('APPLE_P8'), id = Deno.env.get('APPLE_KEY_ID')
    if (!p8 || !id) throw new Error('APPLE_P8 or APPLE_KEY_ID not set')
    kept = { jwt: await appleJWT(p8, id), at: Date.now() }
  }
  return kept.jwt
}

Deno.serve(async (req) => {
  const json = (body: unknown, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } })
  const secret = JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS') ?? '{}')['default']
  const said = req.headers.get('Authorization')
  const opens = (key?: string) => !!key && said === `Bearer ${key}`
  if (!secret || !(opens(secret) || opens(Deno.env.get('PUSH_SEND_KEY')))) return json({ ok: false }, 401)
  const body = await req.json().catch(() => null)
  const admin = createClient(Deno.env.get('SUPABASE_URL')!, secret)
  const answer = await handle(body, admin, fetch, jwt)
  return json(answer.body, answer.status)
})
