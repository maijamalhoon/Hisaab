import {
  GetBucketVersioningCommand,
  GetObjectCommand,
  PutObjectCommand,
  S3Client,
} from "npm:@aws-sdk/client-s3@3.1181.0";
import { RevocationJournal } from "../_shared/revocation_journal.mjs";
import { D1ControlStore } from "../_shared/d1_control_store.mjs";

let cached: RevocationJournal | undefined;
export function journal(): RevocationJournal {
  if (cached) return cached;
  const driver = Deno.env.get("HISAAB_JOURNAL_DRIVER") ?? "s3";
  if (driver === "d1") {
    cached = new RevocationJournal({
      store: new D1ControlStore({
        endpoint: Deno.env.get("HISAAB_CONTROL_ENDPOINT"),
        role: "edge",
        token: Deno.env.get("HISAAB_JOURNAL_CONTROL_TOKEN"),
        recoveryId: Deno.env.get("HISAAB_RECOVERY_ID"),
        registryId: Deno.env.get("HISAAB_CONTROL_REGISTRY_ID"),
      }),
      key: Deno.env.get("HISAAB_REVOCATION_KEY"),
      recoveryId: Deno.env.get("HISAAB_RECOVERY_ID"),
    });
    return cached;
  }
  if (driver !== "s3") throw Error("Unsupported journal driver");
  const bucket = Deno.env.get("HISAAB_JOURNAL_BUCKET");
  const region = Deno.env.get("HISAAB_JOURNAL_REGION");
  const endpoint = Deno.env.get("HISAAB_JOURNAL_ENDPOINT");
  const accessKeyId = Deno.env.get("HISAAB_JOURNAL_ACCESS_KEY_ID");
  const secretAccessKey = Deno.env.get("HISAAB_JOURNAL_SECRET_ACCESS_KEY");
  if (!bucket || !region || !accessKeyId || !secretAccessKey) {
    throw Error("Journal not configured");
  }
  if (endpoint && new URL(endpoint).protocol !== "https:") {
    // Only the loopback-bound contract process may use its synthetic HTTP store.
    if (
      Deno.env.get("HISAAB_BIND_ADDRESS") !== "127.0.0.1" ||
      new URL(endpoint).hostname !== "127.0.0.1"
    ) throw Error("HTTPS required");
  }
  const client = new S3Client({
    defaultUserAgentProvider: async () => [["hisaab-journal", "0.2.0"]],
    region,
    endpoint,
    forcePathStyle: true,
    maxAttempts: 2,
    credentials: { accessKeyId, secretAccessKey },
    requestChecksumCalculation: "WHEN_REQUIRED",
    responseChecksumValidation: "WHEN_REQUIRED",
  });
  const store = {
    async assertSafeStorage() {
      const result = await client.send(
        new GetBucketVersioningCommand({ Bucket: bucket }),
        { abortSignal: AbortSignal.timeout(8000) },
      );
      if (result.Status) throw Error("Versioned journal");
    },
    async get(key: string) {
      let response;
      try {
        response = await client.send(
          new GetObjectCommand({ Bucket: bucket, Key: key }),
          { abortSignal: AbortSignal.timeout(8000) },
        );
      } catch (e) {
        if ((e as Error).name === "NoSuchKey") return null;
        throw e;
      }
      if (!response.Body) throw Error("Invalid journal");
      const reader = response.Body.transformToWebStream().getReader();
      if ((response.ContentLength ?? 0) > 4096) {
        await reader.cancel();
        throw Error("Invalid journal");
      }
      const chunks: Uint8Array[] = [];
      let size = 0;
      while (true) {
        const { value: part, done } = await reader.read();
        if (done) break;
        size += part.length;
        if (size > 4096) {
          await reader.cancel();
          throw Error("Invalid journal");
        }
        chunks.push(part);
      }
      const bytes = new Uint8Array(size);
      let offset = 0;
      for (const part of chunks) {
        bytes.set(part, offset);
        offset += part.length;
      }
      return { bytes };
    },
    async put(key: string, bytes: Uint8Array) {
      await client.send(
        new PutObjectCommand({
          Bucket: bucket,
          Key: key,
          Body: bytes,
          IfNoneMatch: "*",
          ContentType: "application/octet-stream",
          CacheControl: "no-store",
        }),
        { abortSignal: AbortSignal.timeout(8000) },
      );
    },
  };
  cached = new RevocationJournal({
    store,
    key: Deno.env.get("HISAAB_REVOCATION_KEY"),
    recoveryId: Deno.env.get("HISAAB_RECOVERY_ID"),
  });
  return cached;
}
