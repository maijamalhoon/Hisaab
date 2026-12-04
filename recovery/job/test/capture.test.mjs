import test from "node:test";
import assert from "node:assert/strict";
import {
  runScheduledCapture,
  validateCaptureConfiguration,
} from "../src/capture.mjs";
const env = {
  HISAAB_CAPTURE_ENABLED: "true",
  HISAAB_RECOVERY_ID: "dbabgqndqrfsjusljmmo",
  HISAAB_CONTROL_REGISTRY_ID: "656a2090-8e8a-440e-83a9-cf3127cc5a66",
  HISAAB_CONTROL_ENDPOINT: "https://hisaab-control.jamalarain186.workers.dev",
  HISAAB_B2_ACCOUNT_ID: "69a1f9a5824a",
  HISAAB_B2_BUCKET_ID: "56292af1efb93aa5a822041a",
  HISAAB_ARCHIVE_DRIVER: "b2-d1",
  HISAAB_JOURNAL_DRIVER: "d1",
  HISAAB_B2_MODE: "writer",
  HISAAB_B2_KEY_ID: "synthetic",
  HISAAB_B2_APPLICATION_KEY: "synthetic-private-key",
  HISAAB_ARCHIVE_CONTROL_TOKEN: "a".repeat(64),
  HISAAB_JOURNAL_CONTROL_TOKEN: "a".repeat(64),
  HISAAB_SERVICE_BACKUP_KEY: "b".repeat(64),
  HISAAB_REVOCATION_KEY: "c".repeat(64),
  HISAAB_OPERATIONS_DB_URL:
    "postgres://hisaab_archive_worker:synthetic-private@db.dbabgqndqrfsjusljmmo.supabase.co:5432/postgres",
};
const metadata = {
  name: "hisaab-archive-capture",
  namespace: "default",
  executionId: "synthetic-execution",
  scheduledAt: new Date(),
};
test("actual schedule SDK rejects an ordinary public request before the callback", async () => {
  const { POST } = await import("../api/capture.mjs");
  const response = await POST(
    new Request("https://capture.example/api/capture", { method: "POST" }),
  );
  assert.equal(response.status, 400);
});
test("built capture loads its packaged pinned CA with full certificate verification", async () => {
  const { validateCaptureConfiguration: validateBuilt } = await import(
    "../dist/capture.mjs"
  );
  assert.doesNotThrow(() => validateBuilt(env));
});
test("capture refuses disabled/wrong project, driver, database, key and role before work", async () => {
  for (
    const change of [
      { HISAAB_CAPTURE_ENABLED: "false" },
      { HISAAB_RECOVERY_ID: "other" },
      { HISAAB_ARCHIVE_DRIVER: "s3" },
      { HISAAB_ARCHIVE_CONTROL_ROLE: "operator" },
      { HISAAB_SERVICE_BACKUP_KEY: env.HISAAB_REVOCATION_KEY },
      { HISAAB_ARCHIVE_CONTROL_TOKEN: "" },
      { HISAAB_OPERATIONS_DB_URL: "postgres://u:p@evil.test/postgres" },
      {
        HISAAB_OPERATIONS_DB_URL:
          "postgres://postgres:p@db.dbabgqndqrfsjusljmmo.supabase.co/postgres",
      },
      {
        HISAAB_OPERATIONS_DB_URL:
          "postgres://postgres.dbabgqndqrfsjusljmmo:p@aws-0-ap-northeast-2.pooler.supabase.com:5432/postgres",
      },
      {
        HISAAB_OPERATIONS_DB_URL: env.HISAAB_OPERATIONS_DB_URL.replace(
          ":5432",
          ":6543",
        ),
      },
      {
        HISAAB_OPERATIONS_DB_URL: env.HISAAB_OPERATIONS_DB_URL.replace(
          "/postgres",
          "/other",
        ),
      },
      {
        HISAAB_OPERATIONS_DB_URL: env.HISAAB_OPERATIONS_DB_URL +
          "?sslmode=no-verify",
      },
    ]
  ) {
    let called = false;
    await assert.rejects(
      runScheduledCapture(metadata, {
        env: { ...env, ...change },
        run: () => called = true,
      }),
    );
    assert.equal(called, false);
  }
  assert.doesNotThrow(() => validateCaptureConfiguration(env));
  assert.doesNotThrow(() =>
    validateCaptureConfiguration({
      ...env,
      HISAAB_OPERATIONS_DB_URL:
        "postgres://hisaab_archive_worker.dbabgqndqrfsjusljmmo:p@aws-0-ap-northeast-2.pooler.supabase.com:5432/postgres",
    })
  );
});
test("provider-managed password works in source and shipped capture without accepting ambiguous or weak settings", async () => {
  const split = {
    ...env,
    HISAAB_ARCHIVE_DATABASE_PASSWORD: "synthetic:@/?#%+! private",
  };
  delete split.HISAAB_OPERATIONS_DB_URL;
  const { validateCaptureConfiguration: validateBuilt } = await import(
    "../dist/capture.mjs"
  );
  for (const validate of [validateCaptureConfiguration, validateBuilt]) {
    assert.doesNotThrow(() => validate(split));
    assert.throws(() =>
      validate({
        ...split,
        HISAAB_OPERATIONS_DB_URL: env.HISAAB_OPERATIONS_DB_URL,
      })
    );
    assert.throws(() =>
      validate({ ...split, HISAAB_ARCHIVE_DATABASE_PASSWORD: "" })
    );
  }
  let called = false;
  await runScheduledCapture(metadata, {
    env: split,
    run: async () => {
      called = true;
      return { status: "healthy" };
    },
    report: () => {},
  });
  assert.equal(called, true);
});

test("capture retries serially with bounded 30/60s backoff and redacted final failure", async () => {
  const waits = [], reports = [];
  let calls = 0;
  await assert.rejects(
    runScheduledCapture(metadata, {
      env,
      run: async () => {
        calls++;
        throw Error("synthetic-secret-provider-error");
      },
      sleep: async (ms) => waits.push(ms),
      report: (value) => reports.push(value),
    }),
    { message: "Scheduled recovery capture failed." },
  );
  assert.equal(calls, 3);
  assert.deepEqual(waits, [30000, 60000]);
  assert.ok(!JSON.stringify(reports).includes("secret"));
});
test("capture reports healthy only after success and treats warning as failed work", async () => {
  const reports = [];
  let calls = 0;
  await runScheduledCapture(metadata, {
    env,
    sleep: async () => {},
    run: async () => ({ status: ++calls === 1 ? "warning" : "healthy" }),
    report: (value) => reports.push(value),
  });
  assert.deepEqual(reports, [{ event: "capture-retry", attempt: 1 }, {
    event: "verified-checkpoint",
    attempt: 2,
  }]);
});
test("capture cancellation stops retries and a late result cannot report healthy", async () => {
  const controller = new AbortController(), reports = [];
  let calls = 0;
  await assert.rejects(
    runScheduledCapture(metadata, {
      env,
      signal: controller.signal,
      run: async () => {
        calls++;
        controller.abort();
        return { status: "healthy" };
      },
      report: (value) => reports.push(value),
    }),
  );
  assert.equal(calls, 1);
  assert.deepEqual(reports, []);
  await assert.rejects(
    runScheduledCapture({ ...metadata, name: "unknown" }, {
      env,
      run: async () => assert.fail(),
    }),
  );
});
