import EmbeddedPostgres from "embedded-postgres";
import pg from "pg";
import fs from "node:fs/promises";
import path from "node:path";
import { createHash, randomBytes, randomUUID } from "node:crypto";
import { crc32, deflateSync } from "node:zlib";
import { fileURLToPath } from "node:url";
import assert from "node:assert/strict";
globalThis.self = globalThis;
await import("../../supabase/functions/finance-sync/engine.js");
const apply = (r) => JSON.parse(globalThis.hisaabApply(JSON.stringify(r)));
const root = path.dirname(fileURLToPath(import.meta.url));
const directory = path.join(root, "runtime", `wire-${randomUUID()}`);
const cluster = new EmbeddedPostgres({
  databaseDir: directory,
  user: "wire_test",
  password: "synthetic-only",
  port: 56450,
  persistent: true,
  createPostgresUser: false,
  autoRehydrateSymlinks: true,
  postgresFlags: ["-h", "127.0.0.1"],
  onLog: () => {},
  onError: () => {},
});
let db, started = false;
const measurements = {};
async function measure(name, run) {
  const bytes = db.connection.stream.bytesRead, start = performance.now();
  const data = await run();
  measurements[name] = {
    jsonBytes: Buffer.byteLength(JSON.stringify(data)),
    postgresSocketBytes: db.connection.stream.bytesRead - bytes,
    milliseconds: Number((performance.now() - start).toFixed(3)),
  };
}
function png() {
  const chunk = (type, data) => {
    const name = Buffer.from(type),
      length = Buffer.alloc(4),
      sum = Buffer.alloc(4);
    length.writeUInt32BE(data.length);
    sum.writeUInt32BE(crc32(Buffer.concat([name, data])));
    return Buffer.concat([length, name, data, sum]);
  };
  const ihdr = Buffer.alloc(13);
  ihdr.writeUInt32BE(120);
  ihdr.writeUInt32BE(120, 4);
  ihdr[8] = 8;
  ihdr[9] = 2;
  const pixels = Buffer.alloc(120 * (1 + 360));
  for (let y = 0; y < 120; y++) randomBytes(360).copy(pixels, y * 361 + 1);
  return "data:image;base64," +
    Buffer.concat([
      Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
      chunk("IHDR", ihdr),
      chunk("IDAT", deflateSync(pixels)),
      chunk("IEND", Buffer.alloc(0)),
    ]).toString("base64");
}
const kinds = [
  "accounts",
  "people",
  "categories",
  "obligations",
  "budgets",
  "entries",
];
function patchState(base, patch) {
  const next = { ...patch.meta };
  for (const kind of kinds) {
    const map = new Map(base[kind].map((row) => [row.id, row]));
    for (const id of patch.drops[kind] ?? []) map.delete(id);
    for (const row of patch.sets[kind] ?? []) map.set(row.id, row);
    next[kind] = (patch.orders[kind] ?? [...map.keys()]).map((id) =>
      map.get(id)
    );
  }
  return next;
}
try {
  await fs.mkdir(directory, { recursive: true });
  await cluster.initialise();
  await cluster.start();
  started = true;
  db = new pg.Client({
    host: "127.0.0.1",
    port: 56450,
    user: "wire_test",
    password: "synthetic-only",
    database: "postgres",
  });
  await db.connect();
  await db.query(
    `CREATE ROLE anon;CREATE ROLE authenticated;CREATE ROLE service_role BYPASSRLS;CREATE SCHEMA auth;CREATE TABLE auth.users(id uuid PRIMARY KEY);CREATE TABLE auth.sessions(id uuid PRIMARY KEY,user_id uuid REFERENCES auth.users(id),not_after timestamptz);CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$SELECT null::uuid$$;`,
  );
  for (
    const filename
      of (await fs.readdir(path.join(root, "../../supabase/migrations")))
        .filter((n) => n.endsWith(".sql")).sort()
  ) {
    await db.query(
      await fs.readFile(
        path.join(root, "../../supabase/migrations", filename),
        "utf8",
      ),
    );
  }
  const owner = randomUUID(),
    sid = randomUUID(),
    other = randomUUID(),
    otherSid = randomUUID();
  await db.query("INSERT INTO auth.users VALUES($1),($2)", [owner, other]);
  await db.query("INSERT INTO auth.sessions VALUES($1,$2,null),($3,$4,null)", [
    sid,
    owner,
    otherSid,
    other,
  ]);
  async function rpc(name, args) {
    await db.query("SET ROLE service_role");
    try {
      return (await db.query(
        `SELECT public.${name}(${
          args.map((_, i) => "$" + (i + 1)).join(",")
        }) AS result`,
        args,
      )).rows[0].result;
    } finally {
      await db.query("RESET ROLE");
    }
  }
  async function submit(op, kind, payload) {
    const before = await rpc("hisaab_service_compute_read", [owner, sid]);
    const expected = {};
    if (kind === "upsert_profile") {
      expected.profile = before.state?.profile?.revision ?? 0;
    }
    if (kind === "upsert_person") {
      const person = before.state?.people.find((p) => p.id === payload.id);
      if (person) expected["person:" + payload.id] = person.revision;
    }
    const p = { _currency: "PKR", _expected: expected, ...payload };
    const result = apply({ state: before.state, op, kind, payload: p });
    assert.equal(result.status, "accepted", op + ": " + result.reason);
    return rpc("hisaab_wire_commit", [
      owner,
      sid,
      op,
      "a".repeat(64),
      before.cursor,
      JSON.stringify(result.state),
      JSON.stringify({ status: "accepted" }),
      kind,
      JSON.stringify(p),
    ]);
  }
  const photo = png();
  assert.ok(photo.length < 100000 && photo.length > 50000);
  await submit("opening", "create_account", {
    id: "bank",
    name: "Bank",
    kind: "bank",
    amountMinor: "9007199254740993",
    date: "2026-12-01",
  });
  await submit("person", "upsert_person", {
    id: "person",
    name: "Friend",
    relationship: "Friend",
    avatarColorHex: "#A798FF",
    avatarSeed: 1,
    photo,
  });
  await submit("profile", "upsert_profile", {
    name: "Owner",
    color: "#A798FF",
    avatarSeed: 2,
    photo,
  });
  const first = await rpc("hisaab_service_wire_read", [
    owner,
    sid,
    null,
    null,
    null,
  ]);
  assert.equal(first.mode, "full");
  assert.ok(first.state.profile.photo.startsWith("hisaab-photo-v1:"));
  assert.equal(first.state.profile.photo, first.state.people[0].photo);
  const asset = await rpc("hisaab_service_photo_read", [
    owner,
    sid,
    JSON.stringify([first.state.profile.photo]),
  ]);
  assert.equal(asset.assets[first.state.profile.photo], photo);
  const compute = await rpc("hisaab_service_compute_read", [owner, sid]);
  assert.equal(compute.state.profile.photo, null);
  assert.equal(compute.state.people[0].photo, null);
  assert.ok(JSON.stringify(compute).length < 5000);
  const legacy = await rpc("hisaab_service_sync_read", [owner, sid]);
  assert.equal(legacy.state.profile.photo, photo);
  assert.equal(legacy.state.people[0].photo, photo);
  await measure(
    "legacyFull",
    () => rpc("hisaab_service_sync_read", [owner, sid]),
  );
  await measure(
    "computeWithoutPhotos",
    () => rpc("hisaab_service_compute_read", [owner, sid]),
  );
  await measure(
    "fullWire",
    () => rpc("hisaab_service_wire_read", [owner, sid, null, null, null]),
  );
  await measure(
    "onePrivatePhoto",
    () =>
      rpc("hisaab_service_photo_read", [
        owner,
        sid,
        JSON.stringify([first.state.profile.photo]),
      ]),
  );
  console.log(
    "PASS compute and v2 projections omit photo bytes; legacy authority and private exact-version assets remain complete",
  );
  await submit("income", "income", {
    accountId: "bank",
    amountMinor: "1",
    date: "2026-12-02",
  });
  const delta = await rpc("hisaab_service_wire_read", [
    owner,
    sid,
    first.cursor,
    first.epoch,
    first.tag,
  ]);
  assert.equal(delta.mode, "delta");
  await measure(
    "delta",
    () =>
      rpc("hisaab_service_wire_read", [
        owner,
        sid,
        first.cursor,
        first.epoch,
        first.tag,
      ]),
  );
  let projected = first.state;
  for (const patch of delta.patches) projected = patchState(projected, patch);
  const full = await rpc("hisaab_service_wire_read", [
    owner,
    sid,
    null,
    null,
    null,
  ]);
  assert.deepEqual(projected, full.state);
  await measure(
    "unchanged",
    () =>
      rpc("hisaab_service_wire_read", [
        owner,
        sid,
        full.cursor,
        full.epoch,
        full.tag,
      ]),
  );
  assert.equal(projected.accounts[0].balance, "9007199254740994");
  assert.equal(
    (await rpc("hisaab_service_wire_read", [
      owner,
      sid,
      full.cursor,
      full.epoch,
      full.tag,
    ])).unchanged,
    true,
  );
  assert.equal(
    (await rpc("hisaab_service_wire_read", [
      owner,
      sid,
      full.cursor,
      full.epoch,
      "b".repeat(64),
    ])).status,
    "history_review",
  );
  assert.equal(
    (await rpc("hisaab_service_sync_read", [owner, sid])).state.people[0].photo,
    photo,
  );
  console.log(
    "PASS exact deltas, unchanged polls and history-tag guards preserve money and inline backup photos",
  );
  await submit("edit-name", "upsert_person", {
    id: "person",
    name: "Renamed",
    relationship: "Friend",
    avatarColorHex: "#A798FF",
    avatarSeed: 1,
  });
  assert.equal(
    (await rpc("hisaab_service_sync_read", [owner, sid])).state.people[0].photo,
    photo,
  );
  await submit("remove-person-photo", "upsert_person", {
    id: "person",
    name: "Renamed",
    relationship: "Friend",
    avatarColorHex: "#A798FF",
    avatarSeed: 1,
    photo: null,
  });
  assert.equal(
    (await rpc("hisaab_service_sync_read", [owner, sid])).state.people[0].photo,
    null,
  );
  await submit("remove-profile-photo", "upsert_profile", {
    name: "Owner",
    color: "#A798FF",
    avatarSeed: 2,
  });
  assert.equal(
    (await rpc("hisaab_service_photo_read", [
      owner,
      sid,
      JSON.stringify([first.state.profile.photo]),
    ])).status,
    "asset_missing",
  );
  await rpc("hisaab_service_wire_read", [other, otherSid, null, null, null]);
  assert.equal(
    (await rpc("hisaab_service_photo_read", [
      other,
      otherSid,
      JSON.stringify([first.state.profile.photo]),
    ])).status,
    "asset_missing",
  );
  await assert.rejects(
    rpc("hisaab_service_photo_read", [
      owner,
      otherSid,
      JSON.stringify([first.state.profile.photo]),
    ]),
    (e) => e.code === "42501",
  );
  for (const role of ["anon", "authenticated", "hisaab_archive_worker"]) {
    for (
      const signature of [
        "public.hisaab_service_wire_read(uuid,uuid,bigint,integer,text)",
        "public.hisaab_service_compute_read(uuid,uuid)",
        "public.hisaab_wire_commit(uuid,uuid,text,text,bigint,jsonb,jsonb,text,jsonb)",
        "public.hisaab_service_photo_read(uuid,uuid,jsonb)",
      ]
    ) {
      assert.equal(
        (await db.query(
          "SELECT has_function_privilege($1,$2,'EXECUTE') AS allowed",
          [role, signature],
        )).rows[0].allowed,
        false,
      );
    }
  }
  console.log(
    "PASS photo edits/removal, cross-owner denial and API-role isolation cannot expose or resurrect an asset",
  );
  for (let seed = 0; seed < 50; seed++) {
    const before = {
        version: 1,
        currency: "PKR",
        profile: { name: "Before" },
        alerts: [],
      },
      after = {
        version: 1,
        currency: "PKR",
        profile: { name: `After ${seed}` },
        alerts: [`alert-${seed}`],
      };
    for (const [index, kind] of kinds.entries()) {
      before[kind] = Array.from(
        { length: 7 },
        (_, i) => ({
          id: `${kind}-${i}`,
          revision: 1,
          value: "9007199254740993",
          nested: { note: `row ${i}` },
        }),
      );
      const rows = before[kind].filter((_, i) => (i + seed + index) % 4 !== 0)
        .map((row, i) =>
          (i + seed) % 3 === 0
            ? { ...row, revision: 2, value: "-9007199254740993" }
            : row
        );
      rows.push({
        id: `${kind}-new-${seed}`,
        revision: 1,
        value: "1",
        nested: { note: "New" },
      });
      const split = (seed + index) % rows.length;
      after[kind] = [...rows.slice(split), ...rows.slice(0, split)];
    }
    const patch = (await db.query("SELECT hisaab.wire_patch($1,$2) AS patch", [
      before,
      after,
    ])).rows[0].patch;
    assert.deepEqual(patchState(before, patch), after);
  }
  console.log(
    "PASS 300 collection transformations preserve changed fields, removals, ordering, metadata and exact string amounts",
  );
  for (let i = 0; i < 132; i++) {
    await submit(`bounded-${i}`, "income", {
      accountId: "bank",
      amountMinor: "1",
      date: "2026-12-02",
    });
  }
  const bounded = (await db.query(
    "SELECT count(*)::int AS n,coalesce(sum(pg_column_size(patch)),0)::int AS bytes FROM hisaab.sync_wire_deltas WHERE owner_id=$1",
    [owner],
  )).rows[0];
  assert.ok(bounded.n <= 128 && bounded.bytes <= 2097152);
  assert.equal(
    (await rpc("hisaab_service_wire_read", [
      owner,
      sid,
      first.cursor,
      first.epoch,
      first.tag,
    ])).mode,
    "full",
  );
  await db.query(
    "UPDATE hisaab.sync_spaces SET restore_epoch=2 WHERE owner_id=$1",
    [owner],
  );
  assert.equal(
    (await db.query(
      "SELECT count(*)::int AS n FROM hisaab.sync_wire_deltas WHERE owner_id=$1",
      [owner],
    )).rows[0].n,
    0,
  );
  assert.equal(
    (await rpc("hisaab_service_wire_read", [
      owner,
      sid,
      full.cursor,
      1,
      full.tag,
    ])).epoch,
    2,
  );
  console.log(
    "PASS bounded delta retention falls back to full state; a restored epoch invalidates derived history",
  );
  const fingerprints = {};
  for (
    const file of [
      "supabase/migrations/20261203135220_versioned_sync_wire.sql",
      "supabase/functions/finance-sync/index.ts",
      "supabase/functions/finance-sync/admission.ts",
      "app/lib/sync/versioned_transport.dart",
      "app/lib/sync/canonical_sync.dart",
      "app/lib/data/local_database.dart",
      "supabase/operations/incremental_backup.mjs",
      "supabase/operations/service_backup.mjs",
    ]
  ) {
    fingerprints[file] = createHash("sha256").update(
      (await fs.readFile(path.join(root, "../..", file), "utf8")).replace(
        /\r\n/g,
        "\n",
      ),
    ).digest("hex");
  }
  await fs.writeFile(
    path.join(root, "../../docs/feasibility/versioned-wire-results.json"),
    JSON.stringify(
      {
        checkedAt: new Date().toISOString(),
        sourceBaseCommit: "003b9aab6f93cb216533de5e094e579cc15f7373",
        runtime: process.version,
        postgresVersion:
          (await db.query("SHOW server_version")).rows[0].server_version,
        fixture: {
          owners: 1,
          unique120pxPhotos: 1,
          photoOccurrences: 2,
          photoDataUrlBytes: Buffer.byteLength(photo),
          startingMinor: "9007199254740993",
        },
        measurements,
        checks: {
          postgresContractGroups: 5,
          collectionTransformations: 300,
          retainedDeltaRows: bounded.n,
          retainedDeltaBytes: bounded.bytes,
        },
        bounds: {
          deltaRowsPerOwner: 128,
          deltaStoredBytesPerOwner: 2097152,
          maxDeltaResponseBytes: 1048576,
          eligibleDeltaAgeHours: 24,
          clientCacheBytes: 12582912,
          photoBatch: 8,
          clientPhotoVersions: 2048,
        },
        limitations: [
          "Synthetic local PostgreSQL fixture; socket reads include SET ROLE/RESET ROLE overhead and no TLS/HTTP overhead.",
          "One cold observation per operation; not hosted capacity, Edge CPU or phone timing.",
          "Authoritative snapshots and recovery archives retain complete inline photos; only transport/cache uses versions.",
          "Derived server cache and bounded delta storage must be included in the pilot storage budget.",
        ],
        hostedDeployed: false,
        sourceFingerprintPolicy: "SHA-256 of UTF-8 source normalized to LF",
        fingerprints,
      },
      null,
      2,
    ) + "\n",
  );
  console.log(
    JSON.stringify({
      measuredJsonBytes: Object.fromEntries(
        Object.entries(measurements).map((
          [name, row],
        ) => [name, row.jsonBytes]),
      ),
    }),
  );
} finally {
  await db?.end().catch(() => {});
  if (started) await cluster.stop();
  if (
    path.dirname(path.resolve(directory)) !== path.join(root, "runtime") ||
    !path.basename(directory).startsWith("wire-")
  ) throw Error("Unsafe test cleanup target");
  await fs.rm(directory, { recursive: true, force: true });
}
