import { createClient } from "npm:@supabase/supabase-js@2"
import { handle } from "./handle.ts"
// Supabase Edge Function: the event answer (BP app onboarding 74). This file is only its server call (the token, the
// real database and the real model); what it reads and answers is in handle.ts.
// Deploy: supabase functions deploy event-answer --project-ref <ref> --use-api
// Secret: ANTHROPIC_API_KEY, the one moderate-post uses.
//
// The caller's token is checked here as well as by `verify_jwt`, as moderate-post's is: each call spends Anthropic
// credits, so a request with no account, or from an install's quiet anonymous account, never reaches the model.
const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS })
  const json = (body: unknown, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { ...CORS, 'Content-Type': 'application/json' } })

  const key = Deno.env.get('ANTHROPIC_API_KEY')
  if (!key) return json({ interests: [] }, 503)

  const auth = req.headers.get('Authorization') ?? ''
  const token = auth.startsWith('Bearer ') ? auth.slice(7) : ''
  if (!token) return json({ interests: [] }, 401)
  let caller = ''
  try {
    const publishableKeys = JSON.parse(Deno.env.get('SUPABASE_PUBLISHABLE_KEYS') ?? '{}')
    const supabase = createClient(Deno.env.get('SUPABASE_URL')!, publishableKeys['default'])
    const { data: claimsData, error: claimsError } = await supabase.auth.getClaims(token)
    if (claimsError || !claimsData?.claims?.sub) return json({ interests: [] }, 401)
    if (claimsData.claims.is_anonymous === true) return json({ interests: [] }, 403)
    caller = String(claimsData.claims.sub)
  } catch {
    return json({ interests: [] }, 401)
  }

  let body: any
  try { body = await req.json() } catch { return json({ interests: [] }, 400) }

  const admin = createClient(Deno.env.get('SUPABASE_URL')!, JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS') ?? '{}')['default'])
  const ask = (request: object) => fetch('https://api.anthropic.com/v1/messages', {
    method: 'POST',
    headers: { 'x-api-key': key, 'anthropic-version': '2023-06-01', 'content-type': 'application/json' },
    body: JSON.stringify(request),
  })
  const answer = await handle(body, caller, admin, ask)
  return json(answer.body, answer.status)
})
