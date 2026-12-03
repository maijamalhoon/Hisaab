import assert from "node:assert/strict";
import { createHash } from "node:crypto";

// Real local service RPCs and shared command engine. This measures bytes for a
// fixed dataset, not hosted quota billing, CPU, concurrency or actual behaviour.
export async function measureVersionedTraffic(db, users) {
  const totals = Object.fromEntries(["bootstrap", "photos", "compute", "commit", "delta", "unchanged"]
    .map((kind) => [kind, { jsonBytes: 0, postgresSocketBytes: 0, calls: 0 }]));
  const durations = [];
  async function rpc(kind, name, args) {
    const before = db.connection.stream.bytesRead, start = performance.now();
    await db.query("SET ROLE service_role");
    let result;
    try {
      result = (await db.query(`SELECT public.${name}(${args.map((_, i) => `$${i + 1}`).join(",")}) result`, args)).rows[0].result;
    } finally { await db.query("RESET ROLE"); }
    totals[kind].calls++;
    totals[kind].jsonBytes += Buffer.byteLength(JSON.stringify(result));
    totals[kind].postgresSocketBytes += db.connection.stream.bytesRead - before;
    if (kind === "compute") durations.push(performance.now() - start);
    return result;
  }
  for (const owner of users) {
    const sid = "22222222" + owner.slice(8);
    const base = await rpc("bootstrap", "hisaab_service_wire_read", [owner, sid, null, null, null]);
    assert.equal(base.mode, "full");
    const refs = [...new Set([base.state.profile?.photo, ...base.state.people.map((p) => p.photo)]
      .filter((photo) => typeof photo === "string" && photo.startsWith("hisaab-photo-v1:")))];
    for (let i = 0; i < refs.length; i += 8) {
      const assets = await rpc("photos", "hisaab_service_photo_read", [owner, sid, JSON.stringify(refs.slice(i, i + 8))]);
      assert.equal(Object.keys(assets.assets).length, refs.slice(i, i + 8).length);
    }
    const compute = await rpc("compute", "hisaab_service_compute_read", [owner, sid]);
    assert.equal(compute.state.profile.photo, null);
    assert.ok(compute.state.people.every((p) => p.photo === undefined || p.photo === null));
    const op = createHash("sha256").update(`versioned-capacity:${owner}`).digest("hex").slice(0, 32);
    const payload = { _currency: "PKR", _expected: {}, accountId: "bank", amountMinor: "1", date: "2026-12-03" };
    const applied = JSON.parse(globalThis.hisaabApply(JSON.stringify({ state: compute.state, op, kind: "income", payload })));
    assert.equal(applied.status, "accepted");
    const committed = await rpc("commit", "hisaab_wire_commit", [owner, sid, op,
      createHash("sha256").update(JSON.stringify(payload)).digest("hex"), compute.cursor,
      JSON.stringify(applied.state), JSON.stringify({ status: "accepted" }), "income", JSON.stringify(payload)]);
    assert.equal(committed.status, "accepted");
    const delta = await rpc("delta", "hisaab_service_wire_read", [owner, sid, base.cursor, base.epoch, base.tag]);
    assert.equal(delta.mode, "delta");
    const unchanged = await rpc("unchanged", "hisaab_service_wire_read", [owner, sid, delta.cursor, delta.epoch, delta.tag]);
    assert.equal(unchanged.unchanged, true);
  }
  const average = Object.fromEntries(Object.entries(totals).map(([kind, value]) => [kind, {
    ...value, averageJsonBytesPerOwner: Math.ceil(value.jsonBytes / users.length),
    averagePostgresBytesPerOwner: Math.ceil(value.postgresSocketBytes / users.length),
  }]));
  // 2 writes/day/user, 2 devices, 10 additional unchanged polls/day/device;
  // each new write has one unchanged preflight, one compute/commit and two
  // changed pulls. Two initial complete reconciliations + photos per month.
  const days = 30, writes = days * 2, unchangedPolls = days * 10 * 2;
  const project = (count) => {
    const scale = count / users.length;
    const postgresBytes = (totals.bootstrap.postgresSocketBytes * 2 + totals.photos.postgresSocketBytes * 2 +
      (totals.compute.postgresSocketBytes + totals.commit.postgresSocketBytes + totals.delta.postgresSocketBytes * 2 +
        totals.unchanged.postgresSocketBytes) * writes + totals.unchanged.postgresSocketBytes * unchangedPolls) * scale;
    const clientBytes = (totals.bootstrap.jsonBytes * 2 + totals.photos.jsonBytes * 2 +
      (totals.commit.jsonBytes + totals.delta.jsonBytes * 2 + totals.unchanged.jsonBytes) * writes +
        totals.unchanged.jsonBytes * unchangedPolls) * scale;
    return { users: count, days, writesPerUserPerDay: 2, devicesPerUser: 2,
      additionalUnchangedPollsPerDevicePerDay: 10, monthlyFullReconciliationsPerDevice: 1,
      postgresReadBytes: Math.ceil(postgresBytes), clientResponseBytes: Math.ceil(clientBytes) };
  };
  durations.sort((a, b) => a - b);
  return { average, projections: [project(10), project(50)],
    computeRpcLocalMilliseconds: { median: durations[Math.floor(durations.length / 2)], maximum: durations.at(-1) },
    exclusions: ["Actual hosted TLS/HTTP, Auth/session/journal/gateway and retries; local PostgreSQL role/reset overhead is included.",
      "Photo replacements, growing entries/receipts, cache eviction/reinstallation and extra full reconciliations increase traffic.",
      "Postgres read traffic and client response traffic are reported separately; project billing classification must be measured on the provider."] };
}
