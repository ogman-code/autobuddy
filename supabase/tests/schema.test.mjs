// Sicherheits- und Sync-Tests der Datenbank.
// Läuft ohne Docker gegen PostgreSQL in WebAssembly (PGlite); `auth` und
// `storage` sind auf das Nötigste nachgebildet. Aufruf: npm test
import assert from 'node:assert/strict';
import { readFileSync, readdirSync } from 'node:fs';
import { before, describe, test } from 'node:test';
import { PGlite } from '@electric-sql/pglite';

const A = '00000000-0000-4000-8000-00000000000a';
const B = '00000000-0000-4000-8000-00000000000b';
const uuid = (n) => `10000000-0000-4000-8000-${String(n).padStart(12, '0')}`;
const T = (d) => `2026-06-${String(d).padStart(2, '0')}T08:00:00Z`;

let db;

before(async () => {
  db = new PGlite();
  await db.exec(`
    create role anon; create role authenticated; create role service_role bypassrls;
    create schema auth; create schema storage;
    create table auth.users (id uuid primary key);
    create function auth.uid() returns uuid language sql stable as
      $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
    create table storage.buckets (id text primary key, name text, public boolean,
      file_size_limit bigint, allowed_mime_types text[]);
    create table storage.objects (id uuid default gen_random_uuid(), bucket_id text, name text);
    alter table storage.objects enable row level security;
    create function storage.foldername(name text) returns text[] language sql immutable as
      $$ select (string_to_array(name, '/'))[1:array_length(string_to_array(name, '/'), 1) - 1] $$;
    grant usage on schema public, auth, storage to anon, authenticated, service_role;
    grant select, insert, delete on storage.objects to authenticated;
    -- Wie bei Supabase: großzügige Vorgaben, die das Schema selbst einschränken muss.
    alter default privileges in schema public grant all on tables to anon, authenticated, service_role;
  `);
  const dir = new URL('../migrations/', import.meta.url);
  for (const f of readdirSync(dir).sort()) await db.exec(readFileSync(new URL(f, dir), 'utf8'));
  await db.query('insert into auth.users values ($1), ($2)', [A, B]);
});

/** Führt Anweisungen mit den Rechten eines Nutzers aus. */
const as = (user, fn, role = 'authenticated') =>
  db.transaction(async (tx) => {
    await tx.query(`select set_config('request.jwt.claim.sub', $1, true)`, [user ?? '']);
    await tx.exec(`set local role ${role}`);
    return fn(tx);
  });

const upsert = (tx, table, row) => {
  const k = Object.keys(row);
  return tx.query(
    `insert into ${table} (${k}) values (${k.map((_, i) => `$${i + 1}`)})
     on conflict (id) do update set ${k.map((c) => `${c} = excluded.${c}`)}`,
    Object.values(row),
  );
};

const car = (id, extra = {}) => ({
  id, make: 'VW', model: 'Golf', fuel_type: 'petrol', created_at: T(1), updated_at: T(1), ...extra,
});
const trip = (id, vehicle, extra = {}) => ({
  id, vehicle_id: vehicle, started_at: T(2), ended_at: '2026-06-02T09:00:00Z', distance_m: 50000,
  category: 'private', source: 'gps', status: 'confirmed', created_at: T(2), updated_at: T(2), ...extra,
});
const one = async (sql, params) => (await db.query(sql, params)).rows[0];

describe('Zugriffsschutz', () => {
  test('alle 24 Tabellen existieren und haben RLS', async () => {
    const { rows } = await db.query(
      `select relname, relrowsecurity from pg_class
       where relnamespace = 'public'::regnamespace and relkind = 'r'`);
    assert.equal(rows.length, 24);
    assert.deepEqual(rows.filter((r) => !r.relrowsecurity), []);
  });

  test('anonyme Zugriffe sind überall gesperrt', async () => {
    const { rows } = await db.query(`select tablename from pg_tables where schemaname = 'public'`);
    for (const { tablename } of rows) {
      await assert.rejects(
        as(null, (tx) => tx.query(`select * from ${tablename}`), 'anon'), /permission denied/, tablename);
    }
  });

  test('Nutzer sehen nur eigene Fahrzeuge', async () => {
    await as(A, (tx) => upsert(tx, 'vehicles', car(uuid(1))));
    assert.equal((await as(A, (tx) => tx.query('select * from vehicles'))).rows.length, 1);
    assert.equal((await as(B, (tx) => tx.query('select * from vehicles'))).rows.length, 0);
  });

  test('fremde Zeile lässt sich nicht per Upsert übernehmen', async () => {
    await assert.rejects(
      as(B, (tx) => upsert(tx, 'vehicles', car(uuid(1), { model: 'geklaut', updated_at: T(9) }))),
      /row-level security/);
    assert.equal((await one('select model from vehicles where id = $1', [uuid(1)])).model, 'Golf');
  });

  test('Zeilen für andere Nutzer anlegen ist verboten', async () => {
    await assert.rejects(
      as(B, (tx) => upsert(tx, 'vehicles', car(uuid(2), { user_id: A }))), /row-level security/);
  });

  test('Fahrt an fremdes Fahrzeug hängen ist verboten', async () => {
    await assert.rejects(
      as(B, (tx) => upsert(tx, 'trips', trip(uuid(3), uuid(1)))), /foreign key/);
  });

  test('Abonnement und KI-Kontingent sind für Nutzer nur lesbar', async () => {
    for (const sql of [
      `insert into subscriptions (user_id, status) values ('${A}', 'active')`,
      `update subscriptions set status = 'active'`,
      `insert into ai_usage (user_id, period, requests) values ('${A}', '2026-06-01', 0)`,
      `update ai_usage set requests = 0`,
      `insert into mileage_corrections (user_id) values ('${A}')`,
    ]) {
      await assert.rejects(as(A, (tx) => tx.query(sql)), /permission denied/, sql);
    }
  });

  test('Premium gilt nur mit gültigem Server-Eintrag', async () => {
    const premium = async (u) =>
      (await as(u, (tx) => tx.query('select is_premium() as p'))).rows[0].p;
    assert.equal(await premium(A), false);
    await db.query(`insert into subscriptions (user_id, status, expires_at)
                    values ($1, 'active', now() + interval '1 day')`, [A]);
    assert.equal(await premium(A), true);
    assert.equal(await premium(B), false);
    await db.query(`update subscriptions set expires_at = now() - interval '1 day'`);
    assert.equal(await premium(A), false);
  });

  test('Wartungsfunktion ist für Nutzer gesperrt', async () => {
    await assert.rejects(
      as(A, (tx) => tx.query('select purge_deleted_rows()')), /permission denied/);
  });

  test('Dokumente nur im eigenen Ordner', async () => {
    const put = (u, name) =>
      as(u, (tx) => tx.query(`insert into storage.objects (bucket_id, name) values ('documents', $1)`, [name]));
    await put(A, `${A}/schein.pdf`);
    await assert.rejects(put(B, `${A}/x.pdf`), /row-level security/);
    const seen = await as(B, (tx) => tx.query('select * from storage.objects'));
    assert.equal(seen.rows.length, 0);
    assert.equal((await one(`select public from storage.buckets where id = 'documents'`)).public, false);
  });
});

describe('Synchronisierung', () => {
  test('dieselbe Fahrt mehrfach hochgeladen bleibt eine Fahrt', async () => {
    for (let i = 0; i < 3; i++) await as(A, (tx) => upsert(tx, 'trips', trip(uuid(10), uuid(1))));
    assert.equal((await one('select count(*)::int c from trips')).c, 1);
  });

  test('veraltete Änderung verliert, wird aber zum Nachladen markiert', async () => {
    await as(A, (tx) => upsert(tx, 'vehicles', car(uuid(1), { model: 'neu', updated_at: T(8) })));
    const before = await one('select server_updated_at s from vehicles where id = $1', [uuid(1)]);
    await as(A, (tx) => upsert(tx, 'vehicles', car(uuid(1), { model: 'alt', updated_at: T(5) })));
    const after = await one('select model, server_updated_at s from vehicles where id = $1', [uuid(1)]);
    assert.equal(after.model, 'neu');
    assert.ok(after.s > before.s);
  });

  test('vorgehende Geräteuhr wird begrenzt', async () => {
    await as(A, (tx) => upsert(tx, 'vehicles', car(uuid(4), { updated_at: '2099-01-01T00:00:00Z' })));
    const { ok } = await one(
      `select updated_at <= now() + interval '6 minutes' ok from vehicles where id = $1`, [uuid(4)]);
    assert.equal(ok, true);
  });

  test('bestätigte Fahrt ohne Fahrzeug wird abgelehnt', async () => {
    await assert.rejects(as(A, (tx) => upsert(tx, 'trips', trip(uuid(11), null))), /check constraint/);
    await as(A, (tx) => upsert(tx, 'trips', trip(uuid(11), null, { status: 'pending' })));
  });

  test('Korrektur wird einmalig protokolliert', async () => {
    const reading = {
      id: uuid(20), vehicle_id: uuid(1), reading_m: 10060000, recorded_at: T(3), source: 'manual',
      previous_estimate_m: 10050000, created_at: T(3), updated_at: T(3),
    };
    for (let i = 0; i < 2; i++) await as(A, (tx) => upsert(tx, 'mileage_records', reading));
    const { rows } = await as(A, (tx) => tx.query('select difference_m from mileage_corrections'));
    assert.deepEqual(rows.map((r) => Number(r.difference_m)), [10000]);
  });

  test('Einwilligungen sind nachträglich unveränderlich', async () => {
    const c = {
      id: uuid(30), kind: 'terms', granted: true, policy_version: 'v1', decided_at: T(1),
      created_at: T(1), updated_at: T(1),
    };
    await as(A, (tx) => upsert(tx, 'consent_records', c));
    await as(A, (tx) => upsert(tx, 'consent_records', { ...c, granted: false, updated_at: T(9) }));
    assert.equal((await one('select granted from consent_records')).granted, true);
  });
});

describe('Löschung', () => {
  test('alte Grabsteine verschwinden, aktive Daten bleiben', async () => {
    await db.query(`update trips set deleted_at = now() - interval '200 days', updated_at = now() where id = $1`, [uuid(10)]);
    await db.query('select purge_deleted_rows()');
    assert.equal((await one('select count(*)::int c from trips where id = $1', [uuid(10)])).c, 0);
    assert.ok((await one('select count(*)::int c from vehicles')).c > 0);
  });

  test('Konto löschen entfernt alle Daten in allen Tabellen', async () => {
    await db.query('delete from auth.users where id = $1', [A]);
    const { rows } = await db.query(`select tablename from pg_tables where schemaname = 'public'`);
    for (const { tablename } of rows) {
      const col = tablename === 'profiles' ? 'id' : 'user_id';
      const { c } = await one(`select count(*)::int c from ${tablename} where ${col} = $1`, [A]);
      assert.equal(c, 0, tablename);
    }
  });
});
