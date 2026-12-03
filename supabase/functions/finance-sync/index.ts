import { createClient } from "npm:@supabase/supabase-js@2.99.2";
import "./engine.js";
import { journal } from "./journal_store.ts";
import { migrateDevice } from "./device_migration.ts";
import { admission } from "./admission.ts";

declare global {
  var hisaabApply: (request: string) => string;
}
const headers = {
  "Content-Type": "application/json",
  "Cache-Control": "no-store",
};
const reply = (status: number, data: unknown) =>
  new Response(JSON.stringify(data), { status, headers });
const url = Deno.env.get("SUPABASE_URL")!;
const service = createClient(url, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, {
  auth: { persistSession: false, autoRefreshToken: false },
});
const apply = (request: unknown) =>
  JSON.parse(globalThis.hisaabApply(JSON.stringify(request)));

Deno.serve(
  { hostname: Deno.env.get("HISAAB_BIND_ADDRESS") ?? "0.0.0.0" },
  async (request) => {
    if (request.method !== "POST") return reply(405, { error: "Use POST" });
    try {
      const authorization = request.headers.get("Authorization") ?? "";
      if (!authorization.startsWith("Bearer ")) {
        return reply(401, {
          error: "Sign in to sync.",
        });
      }
      const token = authorization.slice(7);
      const { data: identity, error: authError } = await service.auth.getUser(
        token,
      );
      if (authError || !identity.user) {
        return reply(401, {
          error: "Sign in to sync.",
        });
      }
      // getUser verifies the token; the database additionally verifies this live
      // session on every read and commit, including retries after revocation.
      const claims = JSON.parse(
        atob(token.split(".")[1].replace(/-/g, "+").replace(/_/g, "/")),
      );
      const session = claims.session_id;
      if (typeof session !== "string") {
        return reply(401, {
          error: "A live session is required.",
        });
      }
      // Bound the stream before allocating the full request body.
      const reader = request.body?.getReader();
      if (!reader) return reply(400, { error: "Missing request." });
      const chunks: Uint8Array[] = [];
      let size = 0;
      while (true) {
        const { value, done } = await reader.read();
        if (done) break;
        size += value.length;
        if (size > 2097152) {
          await reader.cancel();
          return reply(413, { error: "Request is too large." });
        }
        chunks.push(value);
      }
      const bytes = new Uint8Array(size);
      let offset = 0;
      for (const chunk of chunks) {
        bytes.set(chunk, offset);
        offset += chunk.length;
      }
      const body = JSON.parse(new TextDecoder().decode(bytes));
      if (body.action !== "migrate" && size > 262144) {
        return reply(413, { error: "Request is too large." });
      }
      let revocation;
      let registry;
      try {
        registry = journal();
        revocation = await registry.get(identity.user.id);
      } catch {
        return reply(503, { error: "Account status unavailable. Retry." });
      }
      if (revocation && body.action !== "delete") {
        // Best-effort immediate completion; the independent worker retries
        // durable journal entries even if this device disconnects afterwards.
        await service.rpc("hisaab_finalize_account_deletion", {
          p_owner: identity.user.id,
          p_revoked_at: revocation.revoked_at,
        });
        return reply(200, {
          status: "deleted",
          ownerId: identity.user.id,
          purgeDue: revocation.purge_due_at,
        });
      }
      if (body.action === "delete") {
        if (!revocation) {
          const { error: liveError } = await service.rpc(
            "hisaab_service_sync_read",
            { p_owner: identity.user.id, p_session: session },
          );
          if (liveError) {
            return reply(401, { error: "A live session is required." });
          }
          try {
            revocation = await registry.revoke(identity.user.id);
          } catch {
            return reply(503, {
              error: "Deletion could not be recorded. Retry.",
            });
          }
        }
        const { data, error } = await service.rpc(
          "hisaab_finalize_account_deletion",
          {
            p_owner: identity.user.id,
            p_revoked_at: revocation.revoked_at,
          },
        );
        if (error) {
          return reply(503, {
            error: "Deletion pending. Retry.",
          });
        }
        return reply(200, { ...data, ownerId: identity.user.id });
      }
      const admitted = admission(
        Deno.env.get("HISAAB_SYNC_READY"),
        Deno.env.get("HISAAB_SYNC_OWNERS"),
        Deno.env.get("HISAAB_SYNC_PILOT_LIMIT"),
        identity.user.id,
      );
      if (admitted !== "ready") {
        return reply(admitted === "pilot_access" ? 403 : 503, {
          code: admitted,
          error: "Account sync is not enabled. Device records are kept.",
        });
      }
      if (body.action === "migrate") {
        return reply(
          200,
          {
            ...await migrateDevice(
              body,
              identity.user.id,
              session,
              (name, args) => service.rpc(name, args),
              apply,
            ),
            ownerId: identity.user.id,
          },
        );
      }
      if (body.action === "photos") {
        if (
          !Array.isArray(body.versions) || !body.versions.length ||
          body.versions.length > 8 ||
          new Set(body.versions).size !== body.versions.length ||
          body.versions.some((v: unknown) =>
            typeof v !== "string" || !/^hisaab-photo-v1:[a-f0-9]{64}$/.test(v)
          )
        ) return reply(400, { error: "Invalid photo batch." });
        const { data, error } = await service.rpc("hisaab_service_photo_read", {
          p_owner: identity.user.id,
          p_session: session,
          p_versions: body.versions,
        });
        if (error || !data) {
          return reply(error?.code === "42501" ? 401 : 503, {
            error: "Private photos are unavailable.",
          });
        }
        return reply(200, { ...data, ownerId: identity.user.id });
      }
      if (body.action === "pull" && body.wireVersion === 2) {
        const { data, error } = await service.rpc("hisaab_service_wire_read", {
          p_owner: identity.user.id,
          p_session: session,
          p_after: body.after ?? null,
          p_epoch: body.epoch ?? null,
          p_tag: body.tag ?? null,
        });
        if (error || !data) {
          return reply(error?.code === "42501" ? 401 : 503, {
            error: "Account sync is unavailable.",
          });
        }
        if (
          data.status === "active" && data.mode === "full" && data.state == null
        ) {
          // Shared defaults remain defined by Dart. The empty service has no
          // canonical tag yet, so bootstrap does not publish a cached v2 base.
          return reply(200, {
            status: "active",
            ownerId: identity.user.id,
            cursor: data.cursor,
            epoch: data.epoch,
            state: apply({}).state,
          });
        }
        return reply(200, { ...data, ownerId: identity.user.id });
      }
      if (!["pull", "submit"].includes(body.action)) {
        return reply(400, {
          error: "Invalid action.",
        });
      }
      if (
        body.action === "submit" &&
        (typeof body.op !== "string" || typeof body.kind !== "string" ||
          typeof body.payload !== "object" || !body.payload ||
          Array.isArray(body.payload))
      ) return reply(400, { error: "Invalid command." });
      const encoded = new TextEncoder().encode(
        JSON.stringify({ kind: body.kind, payload: body.payload }),
      );
      const hash = [
        ...new Uint8Array(await crypto.subtle.digest("SHA-256", encoded)),
      ].map((b) => b.toString(16).padStart(2, "0")).join("");
      for (let attempt = 0; attempt < 8; attempt++) {
        const { data: space, error } = await service.rpc(
          body.action === "pull"
            ? "hisaab_service_sync_read"
            : "hisaab_service_compute_read",
          body.action === "pull"
            ? {
              p_owner: identity.user.id,
              p_session: session,
              p_after: body.action === "pull" ? body.after ?? null : null,
              p_epoch: body.action === "pull" ? body.epoch ?? null : null,
            }
            : { p_owner: identity.user.id, p_session: session },
        );
        if (error || !space) {
          return reply(401, {
            error: "Account access needs attention.",
          });
        }
        if (body.action === "pull") {
          return reply(200, {
            ...space,
            ownerId: identity.user.id,
            state: space.unchanged ? null : space.state ?? apply({}).state,
          });
        }
        if (body.epoch !== space.epoch) {
          return reply(200, {
            ownerId: identity.user.id,
            status: "restore_review",
            epoch: space.epoch,
          });
        }
        const result = apply({
          state: space.state,
          op: body.op,
          kind: body.kind,
          payload: body.payload,
        });
        const { data: committed, error: writeError } = await service.rpc(
          "hisaab_wire_commit",
          {
            p_owner: identity.user.id,
            p_session: session,
            p_op: body.op,
            p_hash: hash,
            p_expected: space.cursor,
            p_state: result.state ?? null,
            p_kind: body.kind,
            p_payload: body.payload,
            p_result: {
              status: result.status,
              reason: result.reason,
              code: result.code,
            },
          },
        );
        if (writeError?.code === "23514" && result.status === "accepted") {
          const { data: review, error: reviewError } = await service.rpc(
            "hisaab_sync_commit",
            {
              p_owner: identity.user.id,
              p_session: session,
              p_op: body.op,
              p_hash: hash,
              p_expected: space.cursor,
              p_state: null,
              p_result: {
                status: "review",
                code: "storage_limit",
                reason:
                  "This change exceeds the current storage limit. Keep a backup and review images or contact support.",
              },
            },
          );
          if (!reviewError && review.status !== "retry") {
            return reply(
              200,
              { ...review, ownerId: identity.user.id },
            );
          }
          if (!reviewError) continue;
        }
        if (writeError) {
          return reply(503, {
            error: "Sync could not finish. Device changes are kept.",
          });
        }
        if (committed.status !== "retry") {
          return reply(200, { ...committed, ownerId: identity.user.id });
        }
      }
      return reply(503, { error: "Sync is busy. Retry this same operation." });
    } catch (_) {
      return reply(400, { error: "The request could not finish." });
    }
  },
);
