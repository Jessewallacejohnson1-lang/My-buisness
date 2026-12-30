// A read's speed in yardsticks, for a speed story that holds on a slow or busy machine. One yardstick is the time
// this fixed query takes on the same machine in the same seconds, hashing, grouping and sorting 60,000 rows on no
// table: only the machine's speed moves it, and a slower read moves only the read. The same query as the Town
// feed's speed story (town_feed.test.mjs, which says how the measure was proved).
export const YARDSTICK = `select count(*) from (select md5(g::text) h, g % 977 k from generate_series(1, 60000) g) x
  group by k order by count(*) desc, min(h)`;

// Nine pairs, each a yardstick and the read back to back; the median of each is kept.
export async function inYardsticks(db, read) {
  const pairs = [];
  for (let i = 0; i < 9; i++) {
    let t0 = performance.now();
    await db.query(YARDSTICK);
    const yard = performance.now() - t0;
    t0 = performance.now();
    await read();
    pairs.push({ ms: performance.now() - t0, yard });
  }
  const mid = (xs) => xs.sort((a, b) => a - b)[4];
  return { ms: mid(pairs.map((p) => p.ms)), yard: mid(pairs.map((p) => p.yard)), ratio: mid(pairs.map((p) => p.ms / p.yard)) };
}
