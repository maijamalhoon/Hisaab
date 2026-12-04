import { capture } from "./service_backup.mjs";

const fail = () => {
  throw Error("Restored service verification failed.");
};
const stable = (value) => {
  if (value instanceof Date) return value.toISOString();
  if (Array.isArray(value)) return value.map(stable);
  if (value && typeof value === "object") {
    return Object.fromEntries(
      Object.keys(value).sort().map((key) => [key, stable(value[key])]),
    );
  }
  return value;
};
const rows = (values, kind) =>
  values.map((value) => {
    const row = { ...value };
    for (
      const key of [
        "updated_at",
        "created_at",
        "revoked_at",
        "purge_due_at",
        "purged_at",
      ]
    ) {
      if (row[key] != null) row[key] = new Date(row[key]).toISOString();
    }
    if (kind === "spaces") row.cursor = String(row.cursor);
    return stable(row);
  }).sort((a, b) =>
    `${a.owner_id}:${a.op_id ?? ""}`.localeCompare(
      `${b.owner_id}:${b.op_id ?? ""}`,
    )
  );
const same = (a, b, kind) =>
  JSON.stringify(rows(a, kind)) === JSON.stringify(rows(b, kind));

// Read-only proof after restoration into a freshly created isolated target.
// Exact projections include nested photo/amount strings; receipt IDs/hashes and
// the restrictive revocation union are compared too. No records enter reports.
export async function verifyRestoredService(db, snapshot, {
  currentRevocations,
  restoreEpoch,
  existingRevocations = [],
}) {
  if (!Array.isArray(currentRevocations) || !Number.isInteger(restoreEpoch)) {
    fail();
  }
  const revoked = new Map();
  for (
    const value of [
      ...existingRevocations,
      ...snapshot.revocations,
      ...currentRevocations,
    ]
  ) {
    const previous = revoked.get(value.owner_id);
    if (!previous) revoked.set(value.owner_id, { ...value });
    else {
      for (const field of ["revoked_at", "purge_due_at"]) {
        if (Date.parse(value[field]) < Date.parse(previous[field])) {
          previous[field] = value[field];
        }
      }
    }
  }
  const expectedSpaces = snapshot.spaces.filter((r) => !revoked.has(r.owner_id))
    .map((r) => ({ ...r, restore_epoch: restoreEpoch }));
  const expectedReceipts = snapshot.receipts.filter((r) =>
    !revoked.has(r.owner_id)
  );
  const actual = await capture(db);
  if (
    !same(actual.spaces, expectedSpaces, "spaces") ||
    !same(actual.receipts, expectedReceipts, "receipts") ||
    !same(actual.revocations, [...revoked.values()], "revocations")
  ) fail();
  const sessions =
    (await db.query("SELECT count(*)::int AS n FROM auth.sessions")).rows[0].n;
  const mapped = (await db.query(
    "SELECT count(*)::int AS n FROM auth.users WHERE id=ANY($1::uuid[])",
    [expectedSpaces.map((r) => r.owner_id)],
  )).rows[0].n;
  if (sessions !== 0 || mapped !== expectedSpaces.length) fail();
  return {
    projectionsMatch: true,
    receiptsMatch: true,
    revocationUnionMatches: true,
    sessionsAbsent: true,
    verifiedOwnerMappings: mapped,
    restoredOwners: expectedSpaces.length,
    restoredReceipts: expectedReceipts.length,
    restoreEpoch,
  };
}
