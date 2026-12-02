# Service recovery operator runbook

The source now includes an encrypted archive publisher, S3 adapter, retrying worker, independent health command and nonrepeating restore-generation registry. **No external bucket, always-on worker, independent alert delivery or hosted restore drill is provisioned. The one-hour RPO is not achieved yet.** Identity-provider recovery and an independently current deletion register remain required before real-user rollout.

## Install and protect configuration

Use Node **24.21.0**, then run from the repository root:

```shell
npm ci --ignore-scripts --prefix supabase/operations
npm test --prefix supabase/operations
```

The operations package owns its pinned `pg` and S3 SDK dependencies; it does not depend on the experimental backend package. Keep configuration, recovery keys and archives outside Git. Do not place credentials in command arguments, CI output or issue bodies.

Protected environment variables:

| Variable | Purpose |
| --- | --- |
| `HISAAB_OPERATIONS_DB_URL` | TLS database connection, limited to reading the canonical recovery tables; restore needs a separately authorized connection |
| `HISAAB_SERVICE_BACKUP_KEY` | Independent 256-bit key, 64 hex characters; preserve a protected offline copy |
| `HISAAB_RECOVERY_ID` | Stable 3–63 character lowercase project identity; binds archive objects and control records |
| `HISAAB_ARCHIVE_BUCKET` | Dedicated private, never-versioned S3 bucket with no unrelated content |
| `HISAAB_ARCHIVE_REGION` | Actual provider region |
| `HISAAB_ARCHIVE_ENDPOINT` | Optional HTTPS endpoint for a separately verified compatible S3 service |
| `HISAAB_ARCHIVE_ACCESS_KEY_ID`, `HISAAB_ARCHIVE_SECRET_ACCESS_KEY` | Scoped archive credentials |

The writer needs Get/Put/Delete/List on its `hisaab/<recovery-id>/` prefix and GetBucketVersioning. The independent monitor needs read and versioning-inspection permissions, not the database URL or write/delete permission. The restore-generation object needs conditional-write access only during recovery. Never delete or roll back that registry. Restrict bucket/versioning configuration changes separately from routine credentials.

The adapter rejects versioning-enabled **and versioning-suspended** buckets. Normal deletes on those buckets can leave old object versions. An endpoint with an unsupported versioning query fails closed; do not silently override it. Compatibility, provider retention and private access must be checked on the actual chosen service. This source does not select, purchase or provision storage. [S3 versioning](https://docs.aws.amazon.com/AmazonS3/latest/userguide/Versioning.html), [conditional writes](https://docs.aws.amazon.com/AmazonS3/latest/userguide/conditional-writes.html).

## Publish and independently monitor

```shell
node supabase/operations/recovery_worker.mjs backup
node supabase/operations/recovery_worker.mjs serve
node supabase/operations/recovery_worker.mjs health
node supabase/operations/recovery_worker.mjs verify
```

`backup` captures one repeatable-read transaction, compresses and AES-256-GCM encrypts it, uploads to a new conditional object key, downloads/authenticates the bytes, verifies retention cleanup, then conditionally advances an encrypted latest marker. An interrupted, corrupt or failed run cannot advertise a new healthy checkpoint. Concurrent older runs cannot overwrite a newer marker.

`serve` starts immediately and repeats 15 minutes after success. Failures retry after 30/60/120 seconds, capped at two minutes. Run it under an always-on process supervisor with protected configuration and restart-on-failure. Request/database timeouts bound stuck operations. An owner's sleeping PC or a best-effort GitHub schedule is not the sole production recovery service.

Run `health` **from an independent monitor**, at least every five minutes, with alert delivery tested. It authenticates the small marker and checks actual capture age and the last verified retention sweep. It returns exit **0 healthy**, **2 warning at 45 minutes**, **1 overdue beyond 60 minutes or failed validation**. It does not download the full finance snapshot. `verify` downloads/authenticates the full referenced archive and should run periodically and before recovery. A valid marker alone cannot detect later archive-object damage; never describe marker health as a full restore drill. No alert recipient/service is configured by these tools.

New archive envelopes are compressed v2; reading authenticated uncompressed v1 remains supported. Decompressed data is bounded at 512 MiB. Raw snapshots, signing material, PINs, database keys and sessions are never logged. Worker output includes only checkpoint/status/size and operational counts.

Full snapshots include canonical finance/profile data, inline selected photos, receipts and deletion tombstones. Measure actual compressed size and **upload plus readback** traffic before choosing the pilot cadence. The 15-minute default gives freshness margin, not a free-tier capacity promise. Identity records, Auth configuration, sessions and secrets are excluded; verified identity UUID recovery is a separate required procedure. [Supabase backup coverage and off-site guidance](https://supabase.com/docs/guides/platform/backups).

## Retention and deletion boundaries

Archive expiry is **29 days from the original capture**, not upload time. Each successful publication removes expired objects under its snapshot prefix and checks their absence. Unknown object names fail the sweep. Use a provider lifecycle deadline of at most 29 days as an independent fallback; separately verify physical-copy/version/replication retention. The worker cannot enforce retention after it stops or loses credentials. The monitor alerts on stale sweeps, but cannot itself delete.

Latest-marker and restore-generation records contain no financial records; snapshots, operator downloads and any provider-held copies still need inventory and expiry evidence. Deletion-aware 30-day retention is **not proved** by a synthetic clock test. A separately current revocation journal must survive deletion after a checkpoint; periodic snapshot tombstones do not establish that guarantee. The current account-deletion SQL immediately revokes sessions/removes active data, but its independent revocation integration and all-copy purge drill remain open.

## Recover into an empty service

1. Isolate the incident and stop writes. Preserve device databases and original operation identities. Rebuild reviewed migrations/Edge source in a clean target. Recover verified Auth UUID mappings and provider configuration separately; do not restore sessions.
2. Authenticate the latest independent archive and obtain a private local encrypted copy:

```shell
node supabase/operations/recovery_worker.mjs verify
node supabase/operations/recovery_worker.mjs download <new-private-checkpoint.hisaab-service>
node supabase/operations/recovery_worker.mjs allocate-epoch
```

3. `allocate-epoch` conditionally advances an authenticated counter outside database snapshots and returns a fresh integer. Put that value in protected `HISAAB_RESTORE_EPOCH` for this attempt. Do not reuse it, guess `old + 1`, or restore the registry from an old backup. An interrupted attempt burns its number; allocate again before another attempt. Lost archive responses can also burn numbers safely. Preserve the registry during infrastructure changes.
4. Obtain the **latest independently retained revocation source**, not just the finance checkpoint's tombstones. The local revocation archive must authenticate and be within one hour; even that age check is not proof it contains every immediate deletion. Complete the independent journal integration before accepting real-user recovery.
5. With a separately authorized target connection and key in protected configuration:

```shell
node supabase/operations/service_backup.mjs restore <checkpoint.hisaab-service> <current-revocations.hisaab-service>
```

Restore requires empty canonical spaces **and receipts**, valid checkpoint/epoch and verified identity mappings. It unions revocations, skips revoked owners, preserves exact projections/receipts, applies the allocated fresh epoch and invalidates sessions in one transaction. Future timestamps are rejected even when an operator explicitly allows an old checkpoint in code. CLI restoration does not bypass freshness. Missing identities and failed inserts roll back the whole restore.

6. Verify balances/history/photos/receipts, revoked-owner denial and device epoch reconciliation with synthetic accounts first. Reauthenticate devices and reconcile preserved local copies using original operation identities. Record checkpoint time, completed upload/readback, incident time, achieved RPO and recovery duration. Open writes only after hosted checks pass.
7. Inventory/delete private local downloads and observe every provider copy's retention. Repeat a clean-target drill after recovery/protocol changes.

## Local manual backup

`service_backup.mjs backup <new-file>` and `check <file>` remain available. They create exclusively and authenticate files locally. Copying the file to another folder on the database host is not independent recovery. Manual restore also requires the independently allocated epoch and current revocations described above.

## Verification and rollout

`npm test --prefix supabase/operations` exercises compression/v1 compatibility, tamper/wrong-key rejection, capture-age warnings, failed/corrupt/slow upload, concurrent publication, retention deletion verification, nonrepeating epochs and worker retry behavior. It also runs the actual S3 SDK against a synthetic local HTTP service for signed requests, conditional operations and paginated cleanup; production endpoints require HTTPS. This is not a hosted object-store acceptance test.

`node experiments/backend/canonical-sync-test.mjs` checks real PostgreSQL exact restoration, occupied-target/stale-time/epoch denial, unmapped-identity rollback, sessions and tombstones. `edge-http-test.mjs` exercises the Deno handler with synthetic local identity adapters. CI installs the independent operations lockfile and runs these checks with pinned Node.

Hosted rollout still needs a zero-cost independent destination/runtime/monitor choice, least-privilege grants, tested lifecycle/alerts, identity recovery and current-revocation integration. `schedule-purge.sql` remains an unapplied hosted Cron proposal for the SQL 30-day purge worker. No dashboard configuration or deployment is performed by this source change.
