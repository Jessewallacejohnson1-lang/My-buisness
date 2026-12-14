import { createClient } from "npm:@supabase/supabase-js@2"
// Supabase Edge Function: which of the caller's Facebook friends are already on Block Party (BP app friends 09).
// Deploy: supabase functions deploy facebook-friends
//
// The app sends the Facebook token its own Facebook sign-in or link got. The token is used here once and never kept:
// Graph's /me must be the Facebook account linked to the caller, then /me/friends lists the friends who also use the
// app (Facebook gives no one else), and each is matched to the Block Party account their Facebook is linked to.
// Those accounts are kept as the caller's Facebook friends (save_facebook_friends, friends 14), so the Friends page's
// list stays and grows as friends connect, with the token still never kept.

const GRAPH = 'https://graph.facebook.com/v21.0'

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

  const body = await req.json().catch(() => ({}))
  const facebookToken = typeof body?.facebook_token === 'string' ? body.facebook_token : ''
  if (!facebookToken) return json({ ok: false }, 400)
  const graph = async (path: string) => {
    const res = await fetch(`${GRAPH}${path}`, { headers: { Authorization: `Bearer ${facebookToken}` } })
    return res.ok ? await res.json() : null
  }

  const admin = createClient(Deno.env.get('SUPABASE_URL')!, JSON.parse(Deno.env.get('SUPABASE_SECRET_KEYS') ?? '{}')['default'])

  // The token must be the caller's own linked Facebook, so nobody reads another account's friends.
  const me = await graph('/me?fields=id')
  const { data: found } = await admin.auth.admin.getUserById(caller)
  const own = found?.user?.identities?.find((i) => i.provider === 'facebook')
  const ownId = own?.identity_data?.provider_id ?? own?.identity_data?.sub ?? own?.id
  if (!me?.id || String(ownId) !== String(me.id)) return json({ ok: false }, 403)

  const friendIds = new Set<string>()
  let next: string | null = '/me/friends?limit=500'
  while (next) {
    const page = await graph(next)
    if (!page) return json({ ok: false }, 502)
    for (const f of page.data ?? []) friendIds.add(String(f.id))
    const more: string | undefined = page.paging?.next
    next = more ? more.replace(GRAPH, '') : null
  }
  // The caller's kept pairs become exactly this answer, none included. A failed write still answers the list: the
  // sign-up's step needs only the answer, and the Facebook friends page sends the token again each time it opens
  // while the app still holds it.
  const keep = async (ids: string[]) => {
    const { error } = await admin.rpc('save_facebook_friends', { p_user: caller, p_friends: ids })
    if (error) console.error('save_facebook_friends', error.message)
  }
  if (!friendIds.size) {
    await keep([])
    return json({ ok: true, friends: [] })
  }

  // ponytail: reads every account's identities, a page of 1000 at a time; fine for a town or two. Past that, a
  // service-only SQL function over auth.identities (provider = 'facebook') does it in one read.
  const userIds: string[] = []
  for (let page = 1; ; page++) {
    const { data, error } = await admin.auth.admin.listUsers({ page, perPage: 1000 })
    if (error) return json({ ok: false }, 502)
    for (const u of data.users) {
      if (u.id === caller) continue
      const fb = u.identities?.find((i) => i.provider === 'facebook')
      const fbId = fb?.identity_data?.provider_id ?? fb?.identity_data?.sub ?? fb?.id
      if (fbId && friendIds.has(String(fbId))) userIds.push(u.id)
    }
    if (data.users.length < 1000) break
  }
  await keep(userIds)
  if (!userIds.length) return json({ ok: true, friends: [] })

  // Only finished accounts with a name, as everywhere else people are listed.
  const { data: profiles, error } = await admin.from('town_profiles')
    .select('user_id, display_name, avatar_url').in('user_id', userIds).not('display_name', 'is', null)
  if (error) return json({ ok: false }, 502)
  const friends = (profiles ?? []).map((p) => ({ id: p.user_id, name: p.display_name, avatar_url: p.avatar_url, town: null }))
  return json({ ok: true, friends })
})
