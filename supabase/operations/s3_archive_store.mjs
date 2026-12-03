import {
  DeleteObjectCommand,
  GetBucketVersioningCommand,
  GetObjectCommand,
  HeadObjectCommand,
  ListObjectsV2Command,
  PutObjectCommand,
  S3Client,
} from "@aws-sdk/client-s3";
import { maxArchiveBytes } from "./service_backup.mjs";

export class S3ArchiveStore {
  constructor(
    { bucket, endpoint, region, accessKeyId, secretAccessKey, signal },
  ) {
    if (!bucket || !region || !accessKeyId || !secretAccessKey) {
      throw Error("Archive configuration required.");
    }
    if (endpoint && new URL(endpoint).protocol !== "https:") {
      throw Error("Archive requires HTTPS.");
    }
    this.bucket = bucket;
    this.signal = signal;
    this.client = new S3Client({
      region,
      endpoint,
      forcePathStyle: true,
      maxAttempts: 3,
      credentials: { accessKeyId, secretAccessKey },
      requestChecksumCalculation: "WHEN_REQUIRED",
      responseChecksumValidation: "WHEN_REQUIRED",
    });
  }
  send(command) {
    return this.client.send(command, { abortSignal: this.signal });
  }
  async assertUnversioned() {
    const result = await this.send(
      new GetBucketVersioningCommand({ Bucket: this.bucket }),
    );
    if (result.Status) throw Error("Use an unversioned archive bucket.");
  }
  async assertSafeStorage() {
    await this.assertUnversioned();
  }
  async get(key) {
    let response;
    try {
      response = await this.send(
        new GetObjectCommand({ Bucket: this.bucket, Key: key }),
      );
    } catch (e) {
      if (e.name === "NoSuchKey") return null;
      throw e;
    }
    if (
      !response.Body || !response.ETag ||
      (response.ContentLength ?? 0) > maxArchiveBytes
    ) {
      response.Body?.destroy();
      throw Error("Invalid archive response.");
    }
    const chunks = [];
    let length = 0;
    for await (const chunk of response.Body) {
      length += chunk.length;
      if (length > maxArchiveBytes) {
        response.Body.destroy();
        throw Error("Archive exceeds limit.");
      }
      chunks.push(Buffer.from(chunk));
    }
    return { bytes: Buffer.concat(chunks), etag: response.ETag };
  }
  async put(key, bytes, { absent = false, etag } = {}) {
    if ((!absent && !etag) || bytes.length > maxArchiveBytes) {
      throw Error("Conditional write required.");
    }
    await this.send(
      new PutObjectCommand({
        Bucket: this.bucket,
        Key: key,
        Body: bytes,
        ContentType: "application/octet-stream",
        CacheControl: "no-store",
        ...(absent ? { IfNoneMatch: "*" } : { IfMatch: etag }),
      }),
    );
  }
  async head(key) {
    try {
      const result = await this.send(
        new HeadObjectCommand({ Bucket: this.bucket, Key: key }),
      );
      if (
        !result.ETag || !Number.isSafeInteger(result.ContentLength) ||
        result.ContentLength < 0 || result.ContentLength > maxArchiveBytes
      ) {
        throw Error("Invalid archive metadata.");
      }
      return { etag: result.ETag, bytes: result.ContentLength };
    } catch (error) {
      if (error.$metadata?.httpStatusCode === 404) return null;
      throw error;
    }
  }
  async *list(prefix) {
    let token;
    const seen = new Set();
    do {
      const page = await this.send(
        new ListObjectsV2Command({
          Bucket: this.bucket,
          Prefix: prefix,
          ContinuationToken: token,
        }),
      );
      for (const item of page.Contents ?? []) {
        if (typeof item.Key !== "string" || !item.Key.startsWith(prefix)) {
          throw Error("Invalid archive listing.");
        }
        yield { key: item.Key };
      }
      token = page.IsTruncated ? page.NextContinuationToken : undefined;
      if (page.IsTruncated && (!token || seen.has(token))) {
        throw Error("Invalid archive pagination.");
      }
      seen.add(token);
    } while (token);
  }
  async remove(key) {
    await this.send(new DeleteObjectCommand({ Bucket: this.bucket, Key: key }));
  }
  close() {
    this.client.destroy();
  }
}
