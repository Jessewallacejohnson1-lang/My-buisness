// send-push's work (BP app docs/plans/notifications, tickets 02 and 03): one alert to every phone of each account named,
// each sent to Apple's host for its build (the sandbox for a development build, the live one for TestFlight and the App
// Store). Someone who turned the alert's kind off in Settings > Notifications gets nothing; everyone else's alert
// carries the number for their app icon (push_people). A token Apple calls dead is deleted, and each person's send is
// counted (private.push_sends) for the morning report. The key check and the real clients are in index.ts;
// supabase/tests/send_push_function.test.mjs tests this file.

export const TEAM = '5Z6CXL9QA8'
export const TOPIC = 'Jesse.BlockParty'
export const HOSTS = { sandbox: 'https://api.sandbox.push.apple.com', live: 'https://api.push.apple.com' }
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
// The links the app already opens on their page: an Event, a person, a Group.
const LINK = /^https:\/\/blockpartymn\.com\/(e|n|g)\/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
// A thread or collapse id: Apple takes up to 64 bytes for a collapse id.
const ID = /^[\w.:-]{1,64}$/
// Apple's whole payload is 4 KB at most: a message's words are cut well short of it.
const WORDS = 500
// Phones read per request: each id goes in the URL.
const PAGE = 100
// Apple's reasons that mean the token will never work again (with any 410).
const DEAD = new Set(['BadDeviceToken', 'Unregistered', 'DeviceTokenNotForTopic'])

const base64url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '')
const json64 = (value: unknown) => base64url(new TextEncoder().encode(JSON.stringify(value)))

/** Apple's provider token: a JWT signed with the .p8 key (ES256). Apple takes one for up to an hour. */
export async function appleJWT(p8: string, keyId: string, now = Date.now()): Promise<string> {
  // The key's text with or without its PEM lines, its line breaks real or written as \n.
  const der = Uint8Array.from(atob(p8.replace(/-----[A-Z ]+-----|\\n|\s/g, '')), (c) => c.charCodeAt(0))
  const key = await crypto.subtle.importKey('pkcs8', der, { name: 'ECDSA', namedCurve: 'P-256' }, false, ['sign'])
  const signed = `${json64({ alg: 'ES256', kid: keyId })}.${json64({ iss: TEAM, iat: Math.floor(now / 1000) })}`
  const signature = await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, key, new TextEncoder().encode(signed))
  return `${signed}.${base64url(new Uint8Array(signature))}`
}

type Answer = { status: number; body: Record<string, unknown> }
type Send = (url: string, init: RequestInit) => Promise<Response>
// The service-key client's calls this file makes.
type Db = {
  from(table: string): any
  rpc(name: string, args: Record<string, unknown>): PromiseLike<{ data?: any; error: { code?: string } | null }>
}
type Token = { user_id: string; token: string; sandbox: boolean }

/**
 * body: { user_ids (or one user_id), kind, title?, body, link?, chat?, post?, thread?, collapse? }. `kind` names the
 * alert: the app's switch (message, going_chat, group_chat, friend_request, friend_accepted, event_changed, comment,
 * post_review) and the count's ('test' for a hand-sent one, which no switch stops). No title: Apple shows the app's
 * name. `link` is the page a tap opens (https://blockpartymn.com/e|n|g/<id>); `chat` a chat's id and `post` a post's,
 * which a tap opens. `thread` stacks alerts as one (a chat's id by default); `collapse` replaces the last alert with
 * the same id on the phone.
 */
export async function handle(body: any, db: Db, send: Send, jwt: () => Promise<string>): Promise<Answer> {
  const { user_ids, user_id, kind, title, body: words, link, chat, post, thread, collapse } = body ?? {}
  const users = Array.isArray(user_ids) ? user_ids : user_id != null ? [user_id] : []
  const text = (v: unknown) => typeof v === 'string' && v.trim() !== ''
  if (!users.length || !users.every((u) => UUID.test(String(u))) || !text(kind) || !text(words)
      || (title != null && typeof title !== 'string')) {
    return { status: 400, body: { ok: false, reason: 'user_ids, kind and body are needed' } }
  }
  if ((link != null && !LINK.test(String(link))) || (chat != null && !UUID.test(String(chat)))
      || (post != null && !UUID.test(String(post))) || (thread != null && !ID.test(String(thread)))
      || (collapse != null && !ID.test(String(collapse)))) {
    return { status: 400, body: { ok: false, reason: 'link must be an Event, person or Group link; chat and post ids' } }
  }

  const { data: people, error } = await db.rpc('push_people', { p_users: users, p_kind: kind })
  if (error) {
    console.error('send-push: people not read', error.code)
    return { status: 502, body: { ok: false } }
  }
  const ids: string[] = people.map((p: { user_id: string }) => p.user_id)
  const tokens: Token[] = []
  for (let i = 0; i < ids.length; i += PAGE) {
    const { data, error } = await db.from('push_tokens').select('user_id, token, sandbox').in('user_id', ids.slice(i, i + PAGE))
    if (error) {
      console.error('send-push: tokens not read', error.code)
      return { status: 502, body: { ok: false } }
    }
    tokens.push(...data)
  }

  let bearer = ''
  if (tokens.length) {
    try {
      bearer = await jwt()
    } catch (err) {
      console.error('send-push: no Apple key', String(err).slice(0, 120))
      return { status: 503, body: { ok: false, reason: 'no Apple key' } }
    }
  }
  const cut = Array.from(words as string)
  const alert = { ...(text(title) ? { title } : {}), body: cut.length > WORDS ? cut.slice(0, WORDS - 1).join('') + '…' : words }
  const threadId = thread ?? chat
  // No badge from push_people (any kind but a message or a friend's): left out, so the phone keeps its number.
  const payload = (badge: number | null) => JSON.stringify({
    aps: { alert, sound: 'default', ...(badge == null ? {} : { badge }), ...(threadId ? { 'thread-id': threadId } : {}) },
    kind, ...(link ? { link } : {}), ...(chat ? { chat } : {}), ...(post ? { post } : {}),
  })
  const headers = { authorization: `bearer ${bearer}`, 'apns-topic': TOPIC, 'apns-push-type': 'alert', 'apns-priority': '10',
    ...(collapse ? { 'apns-collapse-id': collapse } : {}) }
  const badges = new Map<string, number | null>(people.map((p: { user_id: string; badge: number | null }) => [p.user_id, p.badge]))

  const delivered = new Map<string, number>()
  const dead: string[] = []
  await Promise.all(tokens.map(async ({ user_id: user, token, sandbox }) => {
    try {
      const res = await send(`${sandbox ? HOSTS.sandbox : HOSTS.live}/3/device/${token}`,
        { method: 'POST', headers, body: payload(badges.get(user) ?? null) })
      if (res.ok) return void delivered.set(user, (delivered.get(user) ?? 0) + 1)
      const reason = String((await res.json().catch(() => ({}))).reason ?? '')
      if (res.status === 410 || DEAD.has(reason)) dead.push(token)
      else console.error('send-push: Apple refused', res.status, reason)
    } catch (err) {
      console.error('send-push: Apple not reached', String(err).slice(0, 120))
    }
  }))

  if (dead.length) {
    const { error: kept } = await db.from('push_tokens').delete().in('token', dead)
    if (kept) console.error('send-push: dead tokens not deleted', kept.code)
  }
  await Promise.all(ids.map(async (user) => {
    const { error: uncounted } = await db.rpc('count_push_send', { p_user: user, p_kind: kind,
      p_tokens: tokens.filter((t) => t.user_id === user).length, p_delivered: delivered.get(user) ?? 0 })
    if (uncounted) console.error('send-push: send not counted', uncounted.code)
  }))
  const sent = [...delivered.values()].reduce((a, b) => a + b, 0)
  return { status: 200, body: { ok: true, people: ids.length, tokens: tokens.length, delivered: sent, dead: dead.length } }
}
