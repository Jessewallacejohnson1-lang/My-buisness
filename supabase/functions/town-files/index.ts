// Supabase Edge Function: town-files — the reads that are the same for everyone, kept as files on Supabase's CDN
// (BP app docs/plans/launch-ready/issues/32-reads-less.md; Jesse, 2026-12-10: "a bigger database does not fix it").
//
// pg_cron's private.wake_town_files calls this every 5 minutes, a minute after the calendar's copy is made again. It
// sends each read in requests.json once, as someone signed out sends it (the public key alone), and puts each answer
// in the public bucket town-files, then files.json naming them. The app answers a read from its file when files.json
// names that exact read (method, path, query, body), the file is under 15 minutes old, and the reader is signed out
// or the read answers everyone the same ("everyone": places, photos, names, schools, activities; their read rules
// are the same for both). Anything else, or a file that can't be read, goes to the database as before. So the rules
// stay in the database: a file holds only what the database answered someone signed out.
//
// The pacing is files.json's own time, not the caller's: a second call within a minute reads nothing, so anyone may
// call it and verify_jwt is off.
//
// Deploy: supabase functions deploy town-files --project-ref lxdgwhvqjqmqliobwjpi, which keeps verify_jwt off from
// supabase/config.toml.
import requests from "./requests.json" with { type: "json" }

// `chain` (launch-ready 35, the Town feed's rolls): sent with the first cards of the chain's answer before it as
// p_last_top, as the app sends its last roll's, so no roll leads with the one before it. files.json names it without them.
export type Request = { file: string; method: string; path: string; query?: string; body?: unknown; everyone: boolean;
                        chain?: boolean }
export type Manifest = { built_at: string; files: Request[] }
// ponytail: one town; a second town's files go under its own folder, with its own requests.
export const TOWN = "st-joseph-mn"
export const BUCKET = "town-files"
const PACE = 60_000

/** Sends each read as someone signed out, keeps each answer that came back whole, then names them in files.json.
 *  `get` sends one read; `put` saves one file; `last` is files.json as it stands (null when there is none).
 *  A failed read keeps its old file out of the new files.json, so the app reads it from the database. */
export async function build(
  list: Request[],
  get: (r: Request) => Promise<Response>,
  put: (file: string, bytes: Uint8Array<ArrayBuffer>) => Promise<void>,
  last: Manifest | null,
  now = new Date(),
): Promise<{ kept: string[]; failed: string[] } | { paced: string }> {
  if (last && now.getTime() - Date.parse(last.built_at) < PACE) return { paced: last.built_at }
  const kept: Request[] = [], failed: string[] = []
  let lastTop: string[] = []
  for (const r of list) {
    try {
      const sent = r.chain && lastTop.length ? { ...r, body: { ...(r.body as object), p_last_top: lastTop } } : r
      const res = await get(sent)
      const bytes = new Uint8Array(await res.arrayBuffer())
      if (!res.ok) throw new Error(`${res.status} ${new TextDecoder().decode(bytes).slice(0, 200)}`)
      const rows = JSON.parse(new TextDecoder().decode(bytes))
      // The app's TownTop.landed keeps a roll's first four rows: up to 3 live ones, then the top's first.
      if (r.chain) lastTop = (rows as { id: string }[]).slice(0, 4).map((x) => x.id).filter(Boolean)
      await put(r.file, bytes)
      const { chain: _, ...named } = r
      kept.push(named)
    } catch (e) {
      console.error("[town-files]", r.file, e instanceof Error ? e.message : String(e))
      failed.push(r.file)
    }
  }
  const manifest: Manifest = { built_at: now.toISOString(), files: kept }
  await put("files.json", new TextEncoder().encode(JSON.stringify(manifest)))
  return { kept: kept.map((r) => r.file), failed }
}

// Only where Deno runs it: the tests import this file in Node (supabase/tests/town_files_function.test.mjs).
if (typeof Deno !== "undefined") Deno.serve(async () => {
  const url = Deno.env.get("SUPABASE_URL")
  const secret = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}")["default"]
  const publishable = JSON.parse(Deno.env.get("SUPABASE_PUBLISHABLE_KEYS") ?? "{}")["default"]
  if (!url || !secret || !publishable) return Response.json({ error: "misconfigured" }, { status: 500 })
  const get = (r: Request) => fetch(`${url}/rest/v1/${r.path}${r.query ? `?${r.query}` : ""}`, {
    method: r.method,
    headers: { apikey: publishable, "Content-Type": "application/json" },
    body: r.method === "GET" ? undefined : JSON.stringify(r.body ?? {}),
  })
  const put = async (file: string, bytes: Uint8Array<ArrayBuffer>) => {
    const res = await fetch(`${url}/storage/v1/object/${BUCKET}/${TOWN}/${file}`, {
      method: "POST",
      headers: { apikey: secret, Authorization: `Bearer ${secret}`, "Content-Type": "application/json",
                 "cache-control": "max-age=60", "x-upsert": "true" },
      body: bytes,
    })
    if (!res.ok) throw new Error(`put ${file}: ${res.status} ${await res.text()}`)
  }
  const lastRes = await fetch(`${url}/storage/v1/object/${BUCKET}/${TOWN}/files.json`,
                              { headers: { apikey: secret, Authorization: `Bearer ${secret}` } })
  const last = lastRes.ok ? await lastRes.json() as Manifest : null
  const did = await build(requests as Request[], get, put, last)
  console.log("[town-files]", JSON.stringify(did))
  return Response.json(did, { status: "failed" in did && did.kept.length === 0 ? 502 : 200 })
})
