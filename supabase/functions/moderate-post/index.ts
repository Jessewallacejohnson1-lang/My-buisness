import { createClient } from "npm:@supabase/supabase-js@2"
import { handle } from "./handle.ts"
// Supabase Edge Function: the instant check. This file is only its server call (the token, the real database and the
// real model); what each request kind reads and answers is in handle.ts.
// Deploy: supabase functions deploy moderate-post
// Secret: supabase secrets set ANTHROPIC_API_KEY=...
//
// The caller's JWT is verified here as well as by `verify_jwt`: this function
// spends Anthropic credits per call, so an unauthenticated request must not
// reach the model. That check was added to the deployed copy and never landed
// in this repo until 2026-09-21 — the repo's version had no auth at all.
const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS })
  const json = (body: unknown, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { ...CORS, 'Content-Type': 'application/json' } })

  const key = Deno.env.get('ANTHROPIC_API_KEY')
  if (!key) return json({ ok: false, reason: 'Moderation unavailable.' }, 503)

  const auth = req.headers.get('Authorization') ?? ''
  const token = auth.startsWith('Bearer ') ? auth.slice(7) : ''
  if (!token) return json({ ok: false, reason: 'Unauthorized.' }, 401)
  let caller = ''
  try {
    const publishableKeys = JSON.parse(Deno.env.get('SUPABASE_PUBLISHABLE_KEYS') ?? '{}')
    const supabase = createClient(Deno.env.get('SUPABASE_URL')!, publishableKeys['default'])
    const { data: claimsData, error: claimsError } = await supabase.auth.getClaims(token)
    if (claimsError || !claimsData?.claims?.sub) return json({ ok: false, reason: 'Unauthorized.' }, 401)
    // An anonymous account (every install's quiet account, 2026-10-09) can't publish,
    // so it never needs a check and must not be able to spend credits on one.
    if (claimsData.claims.is_anonymous === true) return json({ ok: false, reason: 'Sign in to post.' }, 403)
    caller = String(claimsData.claims.sub)
  } catch {
    return json({ ok: false, reason: 'Unauthorized.' }, 401)
  }

  let body: any
  try { body = await req.json() } catch { return json({ ok: false, reason: 'Bad request.' }, 400) }

  const admin = createClient(Deno.env.get('SUPABASE_URL')!, JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS') ?? '{}')['default'])

  const ask = (request: object) => fetch('https://api.anthropic.com/v1/messages', {
    method: 'POST',
    headers: { 'x-api-key': key, 'anthropic-version': '2023-06-01', 'content-type': 'application/json' },
    body: JSON.stringify(request),
  })
  const answer = await handle(body, caller, admin, ask)
  return json(answer.body, answer.status)
})
