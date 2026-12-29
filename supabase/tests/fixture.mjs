// The real database for a story: what a Supabase project has before any migration, then every
// migration, oldest first. A story keeps only its rows. npm test builds it once (globalSetup) and each
// story file starts from a saved copy; a file run on its own builds its own.
import { mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';
import { PGlite } from '@electric-sql/pglite';
import { pg_trgm } from '@electric-sql/pglite/contrib/pg_trgm';

// The platform's extensions a migration uses that PGlite only has as a loadable part.
const extensions = { pg_trgm };

export const migrations = join(dirname(fileURLToPath(import.meta.url)), '..', 'migrations');

export async function realDatabase() {
  const copy = process.env.BP_DB_COPY;
  if (!copy) return build();
  const db = await PGlite.create({ loadDataDir: new Blob([readFileSync(join(copy, 'data.tar'))]), extensions });
  // A saved copy keeps the data but not the session the build left (UTC, function bodies unchecked).
  for (const { name, setting } of JSON.parse(readFileSync(join(copy, 'session.json'), 'utf8'))) {
    await db.query('select set_config($1, $2, false)', [name, setting]);
  }
  return db;
}

// Run once by npm test (--test-global-setup) before any story file: the copy every file starts from.
export async function globalSetup() {
  const db = await build();
  // A copy starts as after a crash (PGlite saves a running database), and the recovery's progress timer
  // would keep every story file's node running forever.
  await db.exec('alter system set log_startup_progress_interval = 0');
  await db.exec('checkpoint'); // or each copy replays the build's log as it starts
  const copy = mkdtempSync(join(tmpdir(), 'bp-db-'));
  const { rows } = await db.query(`select name, setting from pg_settings where source = 'session'`);
  writeFileSync(join(copy, 'session.json'), JSON.stringify(rows));
  writeFileSync(join(copy, 'data.tar'), new Uint8Array(await (await db.dumpDataDir('none')).arrayBuffer()));
  await db.close();
  process.env.BP_DB_COPY = copy;
}

export function globalTeardown() {
  if (process.env.BP_DB_COPY) rmSync(process.env.BP_DB_COPY, { recursive: true, force: true });
}

async function build() {
  const db = await PGlite.create({ extensions });
  await db.exec(`set timezone = 'UTC'`);
  // The API roles (service_role skips row security), their grants and the owner's default grants, and
  // stand-ins for the platform's auth, storage and Realtime (row security on, as live), cron, Vault and pgsql-http,
  // and pg_trgm in schema extensions, as live, and pg_net's http_post.
  // supabase_read_only_user is the role the dashboard's read-only SQL runs as, and so the nightly Promise check
  // (sources/scripts/promise_check.py): it reads every table past row security, writes nothing, and runs only the
  // functions granted to it or to everyone (live: member of pg_read_all_data, read 2026-12-29).
  // No other role may use schema auth, as live. A web call is kept in fake.calls and answered from the
  // one row a story puts in fake.answer, and its time limit is the setting fake.curlopt_timeout; a pg_net call is kept there too, and fails while a story has
  // `set fake.net_down = 'on'`. A pg_cron job is kept by its name in fake.schedules.
  await db.exec(`
    create role anon nologin; create role authenticated nologin; create role service_role nologin bypassrls;
    create role supabase_read_only_user nologin bypassrls; grant pg_read_all_data to supabase_read_only_user;
    create schema extensions; create extension pg_trgm schema extensions; create schema auth; create schema storage; create schema cron; create schema fake;
    grant usage on schema public, extensions, auth, storage to anon, authenticated, service_role;
    alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
    alter default privileges in schema public grant all on functions to anon, authenticated, service_role;
    alter default privileges in schema public grant all on sequences to anon, authenticated, service_role;
    create table auth.users (id uuid primary key, email text, phone text, is_anonymous boolean not null default false,
      encrypted_password text, raw_app_meta_data jsonb, raw_user_meta_data jsonb,
      banned_until timestamptz, email_confirmed_at timestamptz, phone_confirmed_at timestamptz,
      created_at timestamptz default now());
    create table auth.identities (id uuid primary key default gen_random_uuid(), user_id uuid not null references auth.users on delete cascade,
      provider text not null, provider_id text not null, identity_data jsonb not null default '{}', unique (provider_id, provider));
    create function auth.jwt() returns jsonb language sql stable as
      $$ select coalesce(nullif(current_setting('request.jwt.claims', true), ''), '{}')::jsonb $$;
    create function auth.uid() returns uuid language sql stable as
      $$ select coalesce(nullif(current_setting('request.jwt.claim.sub', true), ''),
                         nullif(current_setting('request.jwt.claims', true), '')::jsonb ->> 'sub')::uuid $$;
    create table storage.buckets (id text primary key, name text, public boolean, file_size_limit bigint,
      allowed_mime_types text[]);
    create table storage.objects (id uuid primary key default gen_random_uuid(), bucket_id text, name text,
      created_at timestamptz default now());
    alter table storage.objects enable row level security;
    grant all on storage.buckets, storage.objects to anon, authenticated, service_role;
    create function storage.foldername(name text) returns text[] language sql immutable as
      $$ select (string_to_array(name, '/'))[1:array_length(string_to_array(name, '/'), 1) - 1] $$;
    create table fake.schedules (name text primary key, sched text, cmd text);
    create function cron.schedule(name text, sched text, cmd text) returns bigint language sql as $$
      insert into fake.schedules values (name, sched, cmd) on conflict (name) do update set sched = excluded.sched, cmd = excluded.cmd;
      select 1::bigint $$;
    create function cron.unschedule(name text) returns boolean language sql as $$
      delete from fake.schedules where schedules.name = unschedule.name; select true $$;
    create table cron.job (jobid bigint, jobname text);
    create table cron.job_run_details (jobid bigint, status text, return_message text, start_time timestamptz);
    create schema vault;
    create table vault.decrypted_secrets (name text, decrypted_secret text);
    create table fake.calls (uri text, headers text, content text);
    create table fake.answer (status int, content text);
    create type extensions.http_header as (field varchar, value varchar);
    create type extensions.http_request as (method text, uri varchar, headers extensions.http_header[],
      content_type varchar, content varchar);
    create type extensions.http_response as (status int, content_type varchar, headers extensions.http_header[],
      content varchar);
    create function extensions.http_header(varchar, varchar) returns extensions.http_header language sql
      as $$ select ($1, $2)::extensions.http_header $$;
    create function extensions.http_set_curlopt(varchar, varchar) returns boolean language sql
      as $$ select set_config('fake.' || lower($1), $2, false) is not null $$;
    create function extensions.http(r extensions.http_request) returns extensions.http_response language plpgsql as $$
    begin
      insert into fake.calls values (r.uri, r.headers::text, r.content);
      return (select (a.status, 'application/json', null, a.content)::extensions.http_response from fake.answer a);
    end $$;
    create schema net;
    create function net.http_post(url text, body jsonb default '{}', params jsonb default '{}', headers jsonb default '{}',
                                  timeout_milliseconds int default 5000) returns bigint language plpgsql as $$
    begin
      if current_setting('fake.net_down', true) = 'on' then raise exception 'pg_net: request not queued'; end if;
      insert into fake.calls values (url, headers::text, body::text);
      return 1;
    end $$;
    create schema realtime;
    grant usage on schema realtime to anon, authenticated, service_role;
    create table realtime.messages (id uuid primary key default gen_random_uuid(), extension text, topic text);
    alter table realtime.messages enable row level security;
    grant select, insert on realtime.messages to authenticated;
    create function realtime.topic() returns text language sql stable as
      $$ select current_setting('realtime.topic', true) $$;
    create publication supabase_realtime;
  `);
  // The live rows aren't here, so a migration's own rows that point at them (team_activities' teams) skip
  // their foreign keys while loading. Extensions are the platform's.
  await db.exec('set session_replication_role = replica');
  for (const f of readdirSync(migrations).filter((f) => f.endsWith('.sql')).sort()) {
    try {
      await db.exec(readFileSync(join(migrations, f), 'utf8').replace(/create extension[^;]*;/gi, ''));
    } catch (e) {
      throw new Error(`${f} didn't load: ${e.message}`);
    }
  }
  await db.exec('reset session_replication_role');
  // Most stories' teams have no logos, and their games would wait for them. The story about that turns it on.
  await db.exec('alter table public.club_events disable trigger game_waits_for_logos');
  return db;
}

// The people a story names: on the real schema a row that names someone needs them in auth.users.
export const people = (db, ...ids) => db.query(
  'insert into auth.users (id) select unnest($1::uuid[]) on conflict do nothing', [ids]);

// The sign-in claims that make the real is_admin() true: the flag only the service key writes (admin_by_account).
// A story sets them with `set request.jwt.claims` and clears them with `reset request.jwt.claims`.
export const adminClaims = async () => JSON.stringify({ app_metadata: { admin: true } });
