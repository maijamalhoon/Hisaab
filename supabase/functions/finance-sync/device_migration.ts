// Called only after getUser/live-session and the independent journal gate.
// Clients supply commands; the shared Dart engine, never a client projection,
// determines the complete state. SQL rechecks the empty target atomically.
type MigrationCommand = {
  op: string;
  kind: string;
  payload: Record<string, unknown>;
};
type Rpc = (
  name: string,
  args: Record<string, unknown>,
) => PromiseLike<{ data: any; error: any }>;
const hash = async (value: unknown) =>
  [
    ...new Uint8Array(
      await crypto.subtle.digest(
        "SHA-256",
        new TextEncoder().encode(JSON.stringify(value)),
      ),
    ),
  ].map((n) => n.toString(16).padStart(2, "0")).join("");
export async function migrateDevice(
  body: any,
  owner: string,
  session: string,
  rpc: Rpc,
  apply: (request: unknown) => any,
) {
  const commands = body.commands as MigrationCommand[];
  if (
    !/^device-migration-[a-f0-9]{64}$/.test(body.batch ?? "") ||
    !Array.isArray(commands) || !commands.length || commands.length > 2048 ||
    !Number.isInteger(body.epoch) || body.epoch < 1 ||
    commands.some((c) =>
      !c || !/^[A-Za-z0-9_-]{1,100}$/.test(c.op ?? "") || c.op === body.batch ||
      typeof c.kind !== "string" || !c.payload ||
      typeof c.payload !== "object" || Array.isArray(c.payload)
    ) ||
    new Set(commands.map((c) => c.op)).size !== commands.length
  ) {
    return { status: "invalid_migration" };
  }
  const digest = await hash({ commands });
  const args = {
    p_owner: owner,
    p_session: session,
    p_batch: body.batch,
    p_hash: digest,
    p_epoch: body.epoch,
  };
  const first = await rpc("hisaab_migrate_device", args);
  if (first.error || !first.data) throw Error("Migration access unavailable.");
  let answer = first.data;
  if (answer.status === "ready" && body.preview !== true) {
    const computed = apply({ commands });
    if (computed.status !== "accepted") {
      return { status: "review", reason: computed.reason };
    }
    const receipts = [];
    for (const c of commands) {
      receipts.push({
        op: c.op,
        hash: await hash({ kind: c.kind, payload: c.payload }),
      });
    }
    const committed = await rpc("hisaab_migrate_device", {
      ...args,
      p_state: computed.state,
      p_receipts: receipts,
    });
    if (committed.error || !committed.data) {
      throw Error("Migration was not acknowledged.");
    }
    answer = committed.data;
  }
  if (answer.status === "accepted") {
    const current = await rpc("hisaab_service_sync_read", {
      p_owner: owner,
      p_session: session,
    });
    if (current.error || current.data?.state == null) {
      throw Error("Migration readback unavailable.");
    }
    return {
      ...answer,
      ownerId: owner,
      state: current.data.state,
      cursor: current.data.cursor,
      epoch: current.data.epoch,
    };
  }
  return { ...answer, ownerId: owner };
}
