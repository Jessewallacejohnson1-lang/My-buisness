// Run one query as someone. who is an account's uuid (signed in), null (signed out, role anon),
// or 'service' / 'watch' (that key's role). The role and claims are reset after, pass or fail.
const roles = { service: 'service_role', watch: 'watch' };

export function signedIn(db) {
  return async function as(who, sql, params = [], { anonymous = false } = {}) {
    // A role's rights are checked when a plan is made, so a key's role starts from fresh plans.
    if (roles[who]) await db.exec(`discard plans; set role ${roles[who]}; set request.jwt.claims = '{"role": "${roles[who]}"}'`);
    else if (who == null) await db.exec('set role anon');
    else await db.exec(`set role authenticated; set request.jwt.claims = '${JSON.stringify({ sub: who, is_anonymous: anonymous })}'`);
    try {
      return (await db.query(sql, params)).rows;
    } finally {
      await db.exec('reset role; reset request.jwt.claims');
    }
  };
}
