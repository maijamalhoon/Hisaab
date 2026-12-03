import test from "node:test";
import assert from "node:assert/strict";
import { D1ControlStore } from "../../functions/_shared/d1_control_store.mjs";
import { RevocationJournal } from "../../functions/_shared/revocation_journal.mjs";
import { handleControlRequest } from "../../../recovery/control/worker.mjs";
import {
  fixture,
  head,
  prefix,
  reference,
  registryId,
  revoke,
  tokens,
} from "./support/control_fixture.mjs";

function client(f, role = "archive", overrides = {}) {
  return new D1ControlStore({
    endpoint: "https://hisaab-control.synthetic.workers.dev",
    role,
    token: tokens[role],
    recoveryId: "synthetic-pilot",
    registryId,
    fetch: (url, options) => {
      assert.equal(options.redirect, "error");
      return handleControlRequest(new Request(url, options), f.env);
    },
    ...overrides,
  });
}

test("D1 client binds every request to live project/registry identity and never mistakes another destination for absence", async (t) => {
  const f = fixture(t), store = client(f);
  assert.deepEqual(await store.inspect(), {
    recoveryId: "synthetic-pilot",
    registryId,
    role: "archive",
  });
  assert.equal(await store.get(head), null);
  f.env.HISAAB_REGISTRY_ID = "00000000-0000-4000-8000-000000000002";
  await assert.rejects(store.get(revoke()));
  await assert.rejects(store.assertSafeStorage());
});

test("D1 client round trips ciphertext, requires conditional writes and preserves CAS winner", async (t) => {
  const f = fixture(t),
    store = client(f),
    bytes = new Uint8Array([0, 255, 127, 1]);
  await assert.rejects(store.put(head, bytes));
  await store.put(head, bytes, { absent: true });
  const first = await store.get(head);
  assert.deepEqual(first.bytes, bytes);
  await assert.rejects(store.put(head, bytes, { absent: true }), {
    name: "PreconditionFailed",
  });
  const results = await Promise.allSettled(
    [2, 3].map((n) =>
      store.put(head, new Uint8Array([n]), { etag: first.etag })
    ),
  );
  assert.equal(results.filter((r) => r.status === "fulfilled").length, 1);
  const current = await store.get(head);
  assert.notEqual(current.etag, first.etag);
  assert.equal((await store.head(head)).bytes, 1);
  await assert.rejects(store.put(head, bytes, { etag: first.etag }), {
    name: "PreconditionFailed",
  });
});

test("D1 client enforces role isolation and only conditional reference removal", async (t) => {
  const f = fixture(t),
    archive = client(f),
    edge = client(f, "edge"),
    monitor = client(f, "monitor");
  await archive.put(reference, new Uint8Array([1]), { absent: true });
  const row = await archive.get(reference);
  await assert.rejects(edge.get(reference));
  await assert.rejects(
    monitor.put(head, new Uint8Array([1]), { absent: true }),
  );
  await assert.rejects(archive.remove(reference));
  await assert.rejects(archive.remove(head, { etag: row.etag }));
  await archive.remove(reference, { etag: row.etag });
  assert.equal(await archive.get(reference), null);
});

test("D1 client validates bounded pages and detects repeated or substituted keys", async (t) => {
  const f = fixture(t), edge = client(f, "edge"), archive = client(f);
  for (let i = 1; i <= 101; i++) {
    await edge.put(revoke(i), new Uint8Array([1]), { absent: true });
  }
  const keys = await Array.fromAsync(archive.list(prefix + "revocations/"));
  assert.equal(keys.length, 101);
  assert.equal(new Set(keys.map((row) => row.key)).size, 101);
  for (
    const body of [
      { keys: [revoke(1), revoke(1)], after: null },
      { keys: [head], after: null },
      { keys: [], after: revoke(1) },
      { keys: [] },
    ]
  ) {
    const bad = client(f, "archive", {
      fetch: async () =>
        Response.json(body, { headers: { "cache-control": "no-store" } }),
    });
    await assert.rejects(Array.fromAsync(bad.list(prefix + "revocations/")));
  }
});

test("D1 client fails on unknown 404, quota/outage, oversized responses, corrupt records and stale identity", async (t) => {
  const f = fixture(t);
  for (
    const [status, body] of [[404, {}], [503, {
      error: "private provider details",
    }], [200, { key: head, etag: registryId, value: "Zh==" }]]
  ) {
    const bad = client(f, "archive", {
      fetch: async () =>
        Response.json(body, {
          status,
          headers: { "cache-control": "no-store" },
        }),
    });
    await assert.rejects(
      bad.get(head),
      (error) => !error.message.includes("private provider details"),
    );
  }
  const big = client(f, "archive", {
    fetch: async () =>
      new Response("{}", { headers: { "content-length": "999999" } }),
  });
  await assert.rejects(big.get(head));
  const substituted = client(f, "archive", {
    fetch: async () =>
      Response.json({ key: revoke(), etag: registryId, value: "YQ==" }, {
        headers: { "cache-control": "no-store" },
      }),
  });
  await assert.rejects(substituted.get(head));
  f.db.unavailable = true;
  await assert.rejects(client(f).get(revoke()));
});

test("D1 client validates credential destinations, bounds and cancellation before network calls", async (t) => {
  const f = fixture(t);
  for (
    const endpoint of [
      "http://hisaab-control.synthetic.workers.dev",
      "https://other.test",
      "https://user:pass@hisaab-control.synthetic.workers.dev",
      "https://hisaab-control.synthetic.workers.dev/path",
    ]
  ) {
    assert.throws(() => client(f, "archive", { endpoint }));
  }
  let calls = 0;
  const store = client(f, "archive", {
    fetch: async () => {
      calls++;
      throw Error("secret-token-should-not-escape");
    },
  });
  await assert.rejects(
    store.put(head, new Uint8Array(16385), { absent: true }),
  );
  await assert.rejects(
    store.get(head.replace("synthetic-pilot", "another-pilot")),
  );
  assert.equal(calls, 0);
  await assert.rejects(store.get(head), {
    message: "Independent control request failed.",
  });
  store.close();
  await assert.rejects(store.get(head));
  assert.equal(calls, 1);
});

test("encrypted revocation journal works through D1 with separate operator/Edge/archive roles", async (t) => {
  const f = fixture(t), key = "9a".repeat(32);
  const journalFor = (role, encryptionKey = key) =>
    new RevocationJournal({
      store: client(f, role),
      key: encryptionKey,
      recoveryId: "synthetic-pilot",
    });
  const edge = journalFor("edge"), archive = journalFor("archive");
  await assert.rejects(edge.get("11111111-1111-4111-8111-111111111111"));
  await journalFor("operator").initialize();
  const owner = "11111111-1111-4111-8111-111111111111";
  assert.equal(await edge.get(owner), null);
  const [one, two] = await Promise.all([
    edge.revoke(owner),
    edge.revoke(owner),
  ]);
  assert.deepEqual(one, two);
  assert.deepEqual(await edge.get(owner), one);
  const exported = await archive.export();
  assert.equal(exported.revocations.length, 1);
  assert.equal(exported.revocations[0].owner_id, owner);
  const stored = await client(f).get(await edge.objectKey(owner));
  assert.equal(new TextDecoder().decode(stored.bytes).includes(owner), false);
  await assert.rejects(journalFor("edge", "ab".repeat(32)).get(owner));
});

test("D1 journal outages and replaced settings preserve fail-closed behavior after an earlier absent lookup", async (t) => {
  const f = fixture(t), key = "9a".repeat(32);
  const makeJournal = (role) =>
    new RevocationJournal({
      store: client(f, role),
      key,
      recoveryId: "synthetic-pilot",
    });
  await makeJournal("operator").initialize();
  const edge = makeJournal("edge"),
    owner = "22222222-2222-4222-8222-222222222222";
  assert.equal(await edge.get(owner), null);
  await edge.revoke(owner);
  assert.ok(await edge.get(owner));
  f.db.unavailable = true;
  await assert.rejects(edge.get(owner));
  await assert.rejects(edge.revoke(owner));
  f.db.unavailable = false;
  f.env.HISAAB_REGISTRY_ID = "00000000-0000-4000-8000-000000000002";
  await assert.rejects(edge.get(owner));
});
