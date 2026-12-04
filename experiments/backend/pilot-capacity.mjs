// Volume assessment, not a hosted load test. Only synthetic local data is used.
import EmbeddedPostgres from "embedded-postgres";
import pg from "pg";
import fs from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { createHash } from "node:crypto";
import { deflateSync } from "node:zlib";
import { runBackup, inspectArchive } from "../../supabase/operations/recovery_archive.mjs";
import { measureVersionedTraffic } from "./versioned-capacity.mjs";
import { recoveryMetadataSql } from "../../supabase/operations/incremental_backup.mjs";
import { MemoryStore } from "../../supabase/operations/test/support/memory_archive_store.mjs";
import { capture, seal } from "../../supabase/operations/service_backup.mjs";

const root = path.dirname(fileURLToPath(import.meta.url));
const repo = path.resolve(root, "../..");
const runtime = path.join(root, "runtime", `pilot-capacity-${Date.now()}`);
const port = 56445, log = [];
const cluster = new EmbeddedPostgres({
  databaseDir: runtime,
  user: "capacity_test",
  password: "synthetic-only",
  port,
  persistent: true,
  createPostgresUser: false,
  autoRehydrateSymlinks: true,
  postgresFlags: ["-h", "127.0.0.1"],
  onLog: (m) => log.push(String(m)),
  onError: (m) => log.push(String(m)),
});
const users = Array.from(
  { length: 50 },
  (_, i) => `11111111-1111-4111-8111-${String(i + 1).padStart(12, "0")}`,
);
const scenarios = [
  { name: "light", movementsPerUser: 30, peoplePerUser: 3, photosPerUser: 0 },
  {
    name: "established",
    movementsPerUser: 300,
    peoplePerUser: 10,
    photosPerUser: 2,
  },
  {
    name: "photo-heavy",
    movementsPerUser: 1000,
    peoplePerUser: 20,
    photosPerUser: 11,
  },
];
const gb = (n) => Math.round(n / 1e9 * 1000) / 1000;
globalThis.self = globalThis;
await import("../../supabase/functions/finance-sync/engine.js");
function apply(state, op, kind, payload) {
  const result = JSON.parse(globalThis.hisaabApply(JSON.stringify({
    state,
    op,
    kind,
    payload: { _currency: "PKR", _expected: {}, ...payload },
  })));
  if (result.status !== "accepted") {
    throw Error(`Synthetic ${kind} rejected: ${result.code}`);
  }
  return result.state;
}

// Valid 120px PNG noise is a bounded high-entropy photo stress fixture, not a
// person/avatar design or a claim about typical camera photo compression.
function photo(seed) {
  let x = seed + 1234567;
  const rows = Buffer.alloc(120 * 481);
  for (let y = 0; y < 120; y++) {
    for (let column = 1; column <= 480; column++) {
      x ^= x << 13;
      x ^= x >>> 17;
      x ^= x << 5;
      rows[y * 481 + column] = column % 4 === 0 ? 255 : x & 255;
    }
  }
  function chunk(type, data) {
    const body = Buffer.concat([Buffer.from(type), data]);
    let crc = 0xffffffff;
    for (const byte of body) {
      crc ^= byte;
      for (let bit = 0; bit < 8; bit++) {
        crc = (crc >>> 1) ^ (crc & 1 ? 0xedb88320 : 0);
      }
    }
    const size = Buffer.alloc(4), checksum = Buffer.alloc(4);
    size.writeUInt32BE(data.length);
    checksum.writeUInt32BE((crc ^ 0xffffffff) >>> 0);
    return Buffer.concat([size, body, checksum]);
  }
  const header = Buffer.alloc(13);
  header.writeUInt32BE(120);
  header.writeUInt32BE(120, 4);
  header[8] = 8;
  header[9] = 6;
  const png = Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk("IHDR", header),
    chunk("IDAT", deflateSync(rows)),
    chunk("IEND", Buffer.alloc(0)),
  ]);
  const encoded = `data:image;base64,${png.toString("base64")}`;
  if (encoded.length > 100000) throw Error("Photo fixture exceeds app bound");
  return encoded;
}

function financialTemplate(scenario) {
  let state = JSON.parse(globalThis.hisaabApply("{}")).state;
  for (const kind of ["bank", "cash", "savings"]) {
    state = apply(state, `open_${kind}`, "create_account", {
      id: kind,
      name: `Fixture ${kind}`,
      kind,
      amountMinor: "1000000000",
      date: "2024-01-01",
    });
  }
  for (let i = 0; i < scenario.peoplePerUser; i++) {
    state = apply(state, `person_${i}`, "upsert_person", {
      id: `p${i}`,
      name: `Fixture person ${i}`,
      relationship: "Friend",
      avatarColorHex: "#A798FF",
      avatarSeed: i,
    });
  }
  for (let i = 0; i < scenario.movementsPerUser; i++) {
    state = apply(state, `movement_${i}`, i % 5 === 0 ? "income" : "expense", {
      accountId: "bank",
      amountMinor: String(100 + (i * 79) % 19000),
      categoryId: "cat_food",
      date: `2025-${String(i % 12 + 1).padStart(2, "0")}-${
        String(i % 28 + 1).padStart(2, "0")
      }`,
      note: `Fixture ${i} ${
        createHash("sha256").update(String(i)).digest("hex").slice(0, 24)
      }`,
    });
  }
  return state;
}

let db, started = false, received = 0;
try {
  await cluster.initialise();
  await cluster.start();
  started = true;
  db = new pg.Client({
    host: "127.0.0.1",
    port,
    user: "capacity_test",
    password: "synthetic-only",
    database: "postgres",
  });
  await db.connect();
  db.connection.stream.on("data", (bytes) => received += bytes.length);
  await db.query(
    `CREATE ROLE anon; CREATE ROLE authenticated; CREATE ROLE service_role BYPASSRLS;
    CREATE SCHEMA auth; CREATE TABLE auth.users(id uuid PRIMARY KEY);
    CREATE TABLE auth.sessions(id uuid PRIMARY KEY,user_id uuid REFERENCES auth.users(id) ON DELETE CASCADE,not_after timestamptz);
    CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$SELECT (nullif(current_setting('request.jwt.claims',true),'')::jsonb->>'sub')::uuid$$;`,
  );
  for (
    const file of (await fs.readdir(path.join(repo, "supabase/migrations")))
      .filter((n) => n.endsWith(".sql")).sort()
  ) {
    await db.query(
      await fs.readFile(path.join(repo, "supabase/migrations", file), "utf8"),
    );
  }
  await db.query(
    "INSERT INTO auth.users SELECT value::uuid FROM jsonb_array_elements_text($1)",
    [JSON.stringify(users)],
  );
  await db.query("INSERT INTO auth.sessions(id,user_id) SELECT ('22222222'||substring(id::text from 9))::uuid,id FROM auth.users");
  const results = [];
  for (const scenario of scenarios) {
    await db.query("TRUNCATE hisaab.sync_spaces CASCADE");
    const template = financialTemplate(scenario);
    const operationsPerUser = scenario.movementsPerUser +
      scenario.peoplePerUser + 4;
    const states = users.map((owner, index) => {
      let state = structuredClone(template);
      for (let i = 0; i < scenario.photosPerUser - 1; i++) {
        state.people[i].photo = photo(index * 100 + i);
      }
      state = apply(state, "profile", "upsert_profile", {
        name: `Fixture owner ${index}`,
        color: "#A798FF",
        photo: scenario.photosPerUser ? photo(index * 100 + 99) : null,
        _expected: { profile: 0 },
      });
      return { owner_id: owner, state };
    });
    await db.query(
      `INSERT INTO hisaab.sync_spaces(owner_id,state,cursor)
      SELECT owner_id,state,$2 FROM jsonb_to_recordset($1) AS fixture(owner_id uuid,state jsonb)`,
      [JSON.stringify(states), operationsPerUser],
    );
    for (const owner of users) {
      const receipts = Array.from({ length: operationsPerUser }, (_, i) => ({
        op_id: createHash("sha256").update(`operation:${owner}:${i}`).digest(
          "hex",
        ).slice(0, 32),
        payload_hash: createHash("sha256").update(`${owner}:${i}`).digest(
          "hex",
        ),
      }));
      await db.query(
        `INSERT INTO hisaab.sync_receipts(owner_id,op_id,payload_hash,result)
        SELECT $1,op_id,payload_hash,'{"status":"accepted"}'::jsonb
        FROM jsonb_to_recordset($2) AS fixture(op_id text,payload_hash text)`,
        [owner, JSON.stringify(receipts)],
      );
    }
    await db.query("VACUUM ANALYZE hisaab.sync_spaces");
    await db.query("VACUUM ANALYZE hisaab.sync_receipts");
    const before = received,
      snapshot = await capture(db),
      captureProtocolBytes = received - before;
    const rawSnapshotBytes = Buffer.byteLength(JSON.stringify(snapshot));
    const encryptedArchiveBytes = seal(snapshot, "7a".repeat(32)).length;
    const databaseBytes = Number(
      (await db.query(`SELECT
      pg_total_relation_size('hisaab.sync_spaces')+pg_total_relation_size('hisaab.sync_receipts')+
      pg_total_relation_size('hisaab.sync_wire_deltas') AS bytes`))
        .rows[0].bytes,
    );
    const averageClientSnapshotBytes = Math.ceil(
      states.reduce((total, s) =>
        total +
        Buffer.byteLength(
          JSON.stringify({
            status: "active",
            state: s.state,
            cursor: String(operationsPerUser),
            epoch: 1,
          }),
        ), 0) / users.length,
    );
    const backupBytesPer30Days = captureProtocolBytes * 96 * 30;
    // Assumption: 2 single-command flushes/day/user. Matching-cursor preflight
    // omits its snapshot; final pull and a second device each receive one copy.
    const changedSyncBytesPer30Days = averageClientSnapshotBytes * 2 *
      users.length * 2 * 30;
    const store = new MemoryStore();
    let storeBytes = 0, heads = 0, time = Date.now();
    const originalGet = store.get.bind(store),
      originalPut = store.put.bind(store),
      originalHead = store.head.bind(store);
    store.get = async (k) => {
      const object = await originalGet(k);
      storeBytes += object?.bytes.length ?? 0;
      return object;
    };
    store.put = async (k, bytes, options) => {
      storeBytes += bytes.length;
      return originalPut(k, bytes, options);
    };
    store.head = async (k) => {
      heads++;
      return originalHead(k);
    };
    async function measuredBackup() {
      const protocol = received, body = storeBytes, head = heads;
      const result = await runBackup({
        db,
        store,
        key: "7a".repeat(32),
        recoveryId: "volume-changed",
        clock: () => time,
      });
      return {
        ...result,
        protocolBytes: received - protocol,
        objectStoreBodyBytes: storeBytes - body,
        headRequests: heads - head,
      };
    }
    const baseline = await measuredBackup();
    time = Math.max(Date.now(), time + 1);
    const unchanged = await measuredBackup();
    if (baseline.changedOwners !== 50 || unchanged.changedOwners !== 0) {
      throw Error("Incremental fixture capture mismatch");
    }
    await db.query(
      "INSERT INTO hisaab.sync_receipts(owner_id,op_id,payload_hash,result) VALUES($1,$2,$3,$4)",
      [
        users[0],
        "f".repeat(32),
        "e".repeat(64),
        { status: "review", reason: "Synthetic review receipt" },
      ],
    );
    time = Math.max(Date.now(), time + 1);
    const changedOwner = await measuredBackup();
    if (changedOwner.changedOwners !== 1 || changedOwner.reusedOwners !== 49) {
      throw Error("Receipt-only change not captured");
    }
    const beforeFullVerification = storeBytes;
    await inspectArchive({ store, key: "7a".repeat(32), recoveryId: "volume-changed", now: time, full: true });
    const weeklyFullVerificationBodyBytes = storeBytes - beforeFullVerification;
    const versionedTraffic = await measureVersionedTraffic(db, users);
    const polls = 96 * 30, changes = users.length * 2 * 30, baselines = 5;
    const projectedIncremental = (field) =>
      unchanged[field] * polls +
      Math.max(0, changedOwner[field] - unchanged[field]) * changes +
      Math.max(0, baseline[field] - unchanged[field]) * baselines;
    const incrementalBytes = projectedIncremental("protocolBytes");
    const plan = (await db.query(
      `EXPLAIN (ANALYZE,BUFFERS,FORMAT JSON) ${recoveryMetadataSql}`,
    )).rows[0]["QUERY PLAN"][0];
    const indexes = new Set();
    function collectIndexes(node) {
      if (node["Index Name"]) indexes.add(node["Index Name"]);
      for (const child of node.Plans ?? []) collectIndexes(child);
    }
    collectIndexes(plan.Plan);
    const incremental = {
      baseline,
      unchanged,
      changedOwner,
      estimate: {
        days: 30,
        polls,
        changedOwnerCaptures: changes,
        fullOwnerBaselines: baselines,
        backupEgressGb: gb(incrementalBytes),
        combinedWithChangedClientSyncGb: gb(
          incrementalBytes + changedSyncBytesPer30Days,
        ),
        objectStoreBodyTrafficGb: gb(
          projectedIncremental("objectStoreBodyBytes"),
        ),
        backupOnlyWithin5Gb: incrementalBytes <= 5e9,
      },
      metadataQuery: {
        executionMs: plan["Execution Time"],
        indexes: [...indexes],
      },
    };
    results.push({
      ...scenario,
      users: users.length,
      operationsPerUser,
      databaseBytes,
      databaseScope: "sync_spaces (including wire_state and indexes/TOAST), receipts and derived delta relation before the measured extra command; excludes unrelated/Auth/system relations and bloat growth",
      captureProtocolBytes,
      rawSnapshotBytes,
      encryptedArchiveBytes,
      averageClientSnapshotBytes,
      incremental,
      versionedTraffic,
      weeklyFullVerification: { bodyBytes: weeklyFullVerificationBodyBytes,
        fiveVerificationsPer30DaysBytes: weeklyFullVerificationBodyBytes * 5,
        scope: "actual local archive hydration/authentication, not HEAD reuse; no Supabase financial download" },
      estimate: {
        backupIntervalMinutes: 15,
        days: 30,
        writesPerUserPerDay: 2,
        devicesPerUser: 2,
        backupEgressGb: gb(backupBytesPer30Days),
        changedClientSyncEgressGb: gb(changedSyncBytesPer30Days),
        combinedLowerBoundGb: gb(
          backupBytesPer30Days + changedSyncBytesPer30Days,
        ),
        archiveUploadPlusReadbackGb: gb(encryptedArchiveBytes * 2 * 96 * 30),
        steadyStateArchiveRetentionGb: gb(encryptedArchiveBytes * 96 * 29),
        backupOnlyWithin5Gb: backupBytesPer30Days <= 5e9,
      },
    });
    console.log(
      JSON.stringify({
        scenario: scenario.name,
        ...results.at(-1).estimate,
        incremental: incremental.estimate,
        versioned: versionedTraffic.projections,
      }),
    );
  }
  const sourcePaths = [
    "experiments/backend/pilot-capacity.mjs",
    "experiments/backend/versioned-capacity.mjs",
    "supabase/migrations/20261203135220_versioned_sync_wire.sql",
    "supabase/functions/finance-sync/engine.js",
    "supabase/operations/service_backup.mjs",
    "supabase/operations/recovery_archive.mjs",
    "supabase/operations/recovery_format.mjs",
    "supabase/operations/incremental_backup.mjs",
    "supabase/operations/test/support/memory_archive_store.mjs",
  ];
  const hashes = {};
  for (const file of sourcePaths) {
    hashes[file] = createHash("sha256").update(
      (await fs.readFile(path.join(repo, file), "utf8")).replaceAll(
        "\r\n",
        "\n",
      ),
    ).digest("hex");
  }
  await fs.writeFile(
    path.join(repo, "docs/feasibility/versioned-pilot-capacity-results.json"),
    JSON.stringify(
      {
        checkedAt: new Date().toISOString(),
        sourceBaseCommit: "39aef2c",
        runtime: `Node ${process.versions.node}, PostgreSQL 17.12, synthetic local fixture`,
        results,
        sourceSha256NormalizedLf: hashes,
        limitations: [
          "Volume model, not hosted throughput/concurrency/RAM/availability proof.",
          "Financial templates use the real interpreter; patterns are repeated across owners. Unique high-entropy valid 120px PNGs stress photo bytes; they are not typical camera images.",
          "Synthetic 32-hex-character receipts model stored volume only, not replay/restore acceptance. The separate canonical contract tests own those checks.",
          "Legacy/recovery protocol bytes use local unencrypted PostgreSQL; exclude TLS/network headers, retries, Auth, journal/object-store requests and regional billing differences. The separate versioned model includes its declared unchanged client polls.",
          "Steady-state monthly extrapolation of the current complete dataset; not a prediction of growth or actual user behavior.",
          "Five GB comparison uses the researched Free uncached quota; cache allowance cannot be used as a second private finance quota.",
          "Compression occurs after database download. No external resources were created or billed.",
          "Incremental projection uses measured baseline, unchanged and one receipt-only owner change; assumes 2880 polls, 3000 uncoalesced changed-owner captures and five complete refreshes in 30 days at fixed dataset size. New financial entries may enlarge later captures.",
          "Incremental object-store body bytes include actual in-memory adapter Get/Put payloads; exclude HTTP headers, pagination responses, metadata HEAD bytes, journal operations and provider request pricing. This is not a hosted object-store capacity proof.",
        ],
        sources: [
          "https://supabase.com/pricing",
          "https://supabase.com/docs/guides/platform/manage-your-usage/egress",
        ],
      },
      null,
      2,
    ) + "\n",
  );
} catch (error) {
  console.error(error);
  process.exitCode = 1;
} finally {
  await db?.end();
  if (started) await cluster.stop();
  await fs.writeFile(path.join(runtime, "test.log"), log.join("\n")).catch(
    () => {},
  );
}
