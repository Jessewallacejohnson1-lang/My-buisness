// Supabase Edge Function: sweep-photos — removes the photo files nothing names (BP app break-it 34).
//
// pg_cron's private.wake_sweep_photos calls this once a night. It asks the database which files in avatars,
// event-images and chat-photos are older than 48 hours with no row naming them (public.unused_photos, which only
// the service key may call), and removes them through the Storage API: SQL deletes on storage.objects are refused.
//
// The call carries no login, so verify_jwt is off (supabase/config.toml) and anyone may call it: the request says
// nothing about what goes, the database alone does, and a second call finds the list empty.
//
// Deploy: supabase functions deploy sweep-photos --project-ref lxdgwhvqjqmqliobwjpi

export type File = { bucket: string; name: string }
// 20 lists of 500: 10,000 files a night, more than 20 accounts at their day's limit in the public buckets.
const ROUNDS = 20

/** Lists and removes until the list is empty. `list` reads the next files nothing names; `remove` takes one
 *  bucket's names off Storage and answers how many went. A round that removes nothing stops the run, so a file
 *  Storage won't give up never spins it; `stuck` is how many it left, and the job fails on it (the list is oldest
 *  first, so those files would lead every night's list). */
export async function sweep(
  list: () => Promise<File[]>,
  remove: (bucket: string, names: string[]) => Promise<number>,
): Promise<{ removed: number; stuck: number }> {
  let removed = 0, stuck = 0
  for (let round = 0; round < ROUNDS; round++) {
    const files = await list()
    if (!files.length) break
    let gone = 0
    for (const bucket of new Set(files.map((f) => f.bucket))) {
      gone += await remove(bucket, files.filter((f) => f.bucket === bucket).map((f) => f.name))
    }
    removed += gone
    if (!gone) { stuck = files.length; break }
  }
  return { removed, stuck }
}

// Only where Deno runs it: the tests import this file in Node (supabase/tests/sweep_photos_function.test.mjs).
if (typeof Deno !== "undefined") Deno.serve(async () => {
  const url = Deno.env.get("SUPABASE_URL")
  const secret = JSON.parse(Deno.env.get("SUPABASE_SECRET_KEYS") ?? "{}")["default"]
  if (!url || !secret) return Response.json({ error: "misconfigured" }, { status: 500 })
  // The secret key on both headers, as the service role: plain fetch, so Node's tests import this file as it is.
  const call = async (method: string, path: string, body: unknown) => {
    const res = await fetch(url + path, {
      method, body: JSON.stringify(body),
      headers: { apikey: secret, Authorization: `Bearer ${secret}`, "Content-Type": "application/json" },
    })
    if (!res.ok) throw new Error(`${method} ${path}: ${res.status} ${(await res.text()).slice(0, 200)}`)
    return await res.json()
  }
  try {
    const did = await sweep(
      async () => (await call("POST", "/rest/v1/rpc/unused_photos", {})) as File[],
      async (bucket, names) => ((await call("DELETE", `/storage/v1/object/${bucket}`, { prefixes: names })) as unknown[]).length,
    )
    console.log("[sweep-photos]", JSON.stringify(did))
    return Response.json(did, { status: did.stuck ? 502 : 200 })
  } catch (e) {
    console.error("[sweep-photos]", e instanceof Error ? e.message : String(e))
    return Response.json({ error: "failed" }, { status: 502 })
  }
})
