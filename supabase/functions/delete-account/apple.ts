// Telling Apple an account made with Sign in with Apple is going (App Store 5.1.1(v); BP app onboarding 59). The app
// sends a fresh code from Apple's sheet; this trades it for Apple's token and, just before the account goes, revokes
// it, which takes BlockParty off the phone's Sign in with Apple list. Nothing of Apple's is kept.
// Secrets: supabase secrets set APPLE_KEY_ID=... APPLE_P8="$(cat AuthKey_XXXX.p8)" (Apple Developer, Keys: Sign in
// with Apple). Without them the delete goes on and Apple isn't told.

const TEAM = '5Z6CXL9QA8'
const CLIENT = 'Jesse.BlockParty'
const APPLE = 'https://appleid.apple.com'

export type Key = { id: string; p8: string }
// stale: Apple turned the code down (too old, or used), so the app goes once more without it. null: the key or Apple
// failed, already logged; the delete goes on without telling Apple.
export type Traded = { stale: true } | { token: string; sub: string } | null
type Send = (url: string, init: RequestInit) => Promise<Response>

const base64url = (bytes: Uint8Array) =>
  btoa(String.fromCharCode(...bytes)).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '')
const json64 = (value: unknown) => base64url(new TextEncoder().encode(JSON.stringify(value)))

/** Apple's client secret: a JWT signed with the .p8 key (ES256), good for 5 minutes. */
export async function clientSecret(key: Key, now = Date.now()): Promise<string> {
  const der = Uint8Array.from(atob(key.p8.replace(/-----[A-Z ]+-----|\s/g, '')), (c) => c.charCodeAt(0))
  const signer = await crypto.subtle.importKey('pkcs8', der, { name: 'ECDSA', namedCurve: 'P-256' }, false, ['sign'])
  const iat = Math.floor(now / 1000)
  const signed = `${json64({ alg: 'ES256', kid: key.id })}.${json64({ iss: TEAM, iat, exp: iat + 300, aud: APPLE, sub: CLIENT })}`
  const signature = await crypto.subtle.sign({ name: 'ECDSA', hash: 'SHA-256' }, signer, new TextEncoder().encode(signed))
  return `${signed}.${base64url(new Uint8Array(signature))}`
}

/** Trades the app's code for Apple's refresh token and the Apple user id it belongs to. */
export async function trade(code: string, key: Key | null, send: Send = fetch): Promise<Traded> {
  if (!key) {
    console.error('delete-account: no Apple key, Apple not told')
    return null
  }
  try {
    const res = await send(`${APPLE}/auth/token`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({ client_id: CLIENT, client_secret: await clientSecret(key), code, grant_type: 'authorization_code' }),
    })
    const body = await res.json().catch(() => ({}))
    if (body.error === 'invalid_grant') return { stale: true }
    if (!res.ok || !body.refresh_token || !body.id_token) {
      console.error('delete-account: Apple token refused', res.status, body.error)
      return null
    }
    // Straight from Apple over TLS, so its id token's body is read, not checked again.
    const claims = JSON.parse(atob(String(body.id_token).split('.')[1].replace(/-/g, '+').replace(/_/g, '/')))
    return { token: body.refresh_token, sub: String(claims.sub) }
  } catch (err) {
    console.error('delete-account: Apple token failed', String(err).slice(0, 120))
    return null
  }
}

/** Revokes the token; false (logged) when Apple didn't take it. */
export async function revoke(token: string, key: Key, send: Send = fetch): Promise<boolean> {
  try {
    const res = await send(`${APPLE}/auth/revoke`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: new URLSearchParams({ client_id: CLIENT, client_secret: await clientSecret(key), token, token_type_hint: 'refresh_token' }),
    })
    if (!res.ok) console.error('delete-account: Apple revoke refused', res.status)
    return res.ok
  } catch (err) {
    console.error('delete-account: Apple revoke failed', String(err).slice(0, 120))
    return false
  }
}
