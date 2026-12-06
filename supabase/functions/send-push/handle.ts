// send-push's work (BP app docs/plans/notifications, ticket 02): one alert to every phone of one account, each sent to
// Apple's host for its build (the sandbox for a development build, the live one for TestFlight and the App Store). A
// token Apple calls dead is deleted, and every send is counted (private.push_sends) for the morning report. The key
// check and the real clients are in index.ts; supabase/tests/send_push_function.test.mjs tests this file.

export const TEAM = '5Z6CXL9QA8'
export const TOPIC = 'Jesse.BlockParty'
export const HOSTS = { sandbox: 'https://api.sandbox.push.apple.com', live: 'https://api.push.apple.com' }
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
// The links the app already opens on their page: an Event, a person, a Group.
const LINK = /^https:\/\/blockpartymn\.com\/(e|n|g)\/[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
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
  rpc(name: string, args: Record<string, unknown>): PromiseLike<{ error: { code?: string } | null }>
}

/**
 * body: { user_id, kind, title, body, link?, chat? }. `kind` names the alert for the count ('test' for a hand-sent one);
 * `link` is the page a tap opens (https://blockpartymn.com/e|n|g/<id>); `chat` a chat's id, which a tap opens and which
 * stacks that chat's alerts as one.
 */
export async function handle(body: any, db: Db, send: Send, jwt: () => Promise<string>): Promise<Answer> {
  const { user_id: user, kind, title, body: words, link, chat } = body ?? {}
  const text = (v: unknown) => typeof v === 'string' && v.trim() !== ''
  if (!UUID.test(String(user)) || !text(kind) || !text(title) || !text(words)) {
    return { status: 400, body: { ok: false, reason: 'user_id, kind, title and body are needed' } }
  }
  if ((link != null && !LINK.test(String(link))) || (chat != null && !UUID.test(String(chat)))) {
    return { status: 400, body: { ok: false, reason: 'link must be an Event, person or Group link; chat a chat id' } }
  }

  const { data: tokens, error } = await db.from('push_tokens').select('token, sandbox').eq('user_id', user)
  if (error) {
    console.error('send-push: tokens not read', error.code)
    return { status: 502, body: { ok: false } }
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
  const aps: Record<string, unknown> = { alert: { title, body: words }, sound: 'default' }
  if (chat) aps['thread-id'] = chat
  const payload = JSON.stringify({ aps, ...(link ? { link } : {}), ...(chat ? { chat } : {}) })

  let delivered = 0
  const dead: string[] = []
  await Promise.all(tokens.map(async ({ token, sandbox }: { token: string; sandbox: boolean }) => {
    try {
      const res = await send(`${sandbox ? HOSTS.sandbox : HOSTS.live}/3/device/${token}`, {
        method: 'POST',
        headers: { authorization: `bearer ${bearer}`, 'apns-topic': TOPIC, 'apns-push-type': 'alert', 'apns-priority': '10' },
        body: payload,
      })
      if (res.ok) return void delivered++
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
  const { error: uncounted } = await db.rpc('count_push_send',
    { p_user: user, p_kind: kind, p_tokens: tokens.length, p_delivered: delivered })
  if (uncounted) console.error('send-push: send not counted', uncounted.code)
  return { status: 200, body: { ok: true, tokens: tokens.length, delivered, dead: dead.length } }
}
