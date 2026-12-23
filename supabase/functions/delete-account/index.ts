import { createClient } from "npm:@supabase/supabase-js@2"
import { type Key, revoke, trade } from "./apple.ts"
// Supabase Edge Function: a person deletes their own account from Settings (BP app docs/plans/launch-ready, ticket 01;
// Apple 5.1.1(v)). The token says who; nothing in the request does.
// Deploy: supabase functions deploy delete-account
//
// Rows, then files, then the account, so a failure leaves a person who can still sign in and try again, and the retry
// finishes the job. Settings, "No account found" and "Come back when you're 13" all ask here (BP app codebase-health-5
// 01); `public.delete_my_account` stays on the server for app versions from before that.
// An account made with Apple sends `apple_code`, a fresh code from Apple's sheet: Apple is told last, just before the
// account goes, so a failed try leaves Apple's sign-in working for the next one (apple.ts; BP app onboarding 59).

// Every bucket a person's own files sit in, each under a folder named by their id. SQL deletes on storage.objects are
// refused, and only the service key can remove from `avatars` and `chat-photos`.
const BUCKETS = ['avatars', 'event-images', 'chat-photos']
const PAGE = 100

Deno.serve(async (req) => {
  const json = (body: unknown, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } })

  const auth = req.headers.get('Authorization') ?? ''
  const token = auth.startsWith('Bearer ') ? auth.slice(7) : ''
  if (!token) return json({ ok: false }, 401)
  let caller = ''
  try {
    const publishableKeys = JSON.parse(Deno.env.get('SUPABASE_PUBLISHABLE_KEYS') ?? '{}')
    const supabase = createClient(Deno.env.get('SUPABASE_URL')!, publishableKeys['default'])
    const { data, error } = await supabase.auth.getClaims(token)
    if (error || !data?.claims?.sub) return json({ ok: false }, 401)
    caller = String(data.claims.sub)
  } catch {
    return json({ ok: false }, 401)
  }

  const admin = createClient(Deno.env.get('SUPABASE_URL')!, JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS') ?? '{}')['default'])

  // Only a code Apple turns down asks the app to try again (it goes once more without the code); with no key, Apple down, or
  // another Apple ID on the phone than the account's own, the account still goes and Apple isn't told.
  const body = await req.json().catch(() => ({}))
  const appleKey: Key | null = Deno.env.get('APPLE_KEY_ID') && Deno.env.get('APPLE_P8')
    ? { id: Deno.env.get('APPLE_KEY_ID')!, p8: Deno.env.get('APPLE_P8')! } : null
  let appleToken = ''
  if (typeof body?.apple_code === 'string' && body.apple_code) {
    const traded = await trade(body.apple_code, appleKey)
    if (traded && 'stale' in traded) return json({ ok: false, apple: 'stale' }, 409)
    if (traded) {
      const { data: found } = await admin.auth.admin.getUserById(caller)
      const own = found?.user?.identities?.find((i) => i.provider === 'apple')
      const ownSub = own?.identity_data?.sub ?? own?.id
      if (ownSub === traded.sub) appleToken = traded.token
      else console.error('delete-account: the phone\'s Apple ID is not this account\'s, Apple not told')
    }
  }

  const { data: keep, error: rows } = await admin.rpc('clear_account_rows', { p_user: caller })
  if (rows) {
    console.error('delete-account: rows failed', rows.code)
    return json({ ok: false }, 502)
  }
  const kept = new Set<string>(keep ?? [])

  // A list returns one page, so this lists until nothing's left but what stays. A file named in an open chat report
  // stays in the list, so the next page starts past those.
  const emptyFolder = async (bucket: string) => {
    const files = admin.storage.from(bucket)
    let offset = 0
    while (true) {
      const { data: page, error } = await files.list(caller, { limit: PAGE, offset })
      if (error) throw error
      if (!page?.length) return
      const paths = page.map((f) => `${caller}/${f.name}`).filter((path) => !kept.has(path))
      if (paths.length) {
        const { data: removed, error: failed } = await files.remove(paths)
        if (failed) throw failed
        if (!removed?.length) throw new Error('nothing removed')
      }
      offset += page.length - paths.length
    }
  }
  try {
    for (const bucket of BUCKETS) await emptyFolder(bucket)
  } catch (err) {
    console.error('delete-account: files failed', String(err).slice(0, 120))
    return json({ ok: false }, 502)
  }

  if (appleToken && appleKey) await revoke(appleToken, appleKey)

  // A 404 is a retry after a reply that got lost: the account already went, which is what they asked for.
  const { error: gone } = await admin.auth.admin.deleteUser(caller)
  if (gone && gone.status !== 404) {
    console.error('delete-account: account failed', gone.status)
    return json({ ok: false }, 502)
  }
  return json({ ok: true })
})
