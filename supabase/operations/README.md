# Service recovery operator runbook

These tools are a tested recovery foundation. Scheduled independent storage, alert delivery, identity-provider recovery and a hosted restore drill are still required. No hourly job or external archive has been provisioned. The approved **RPO is at most one hour**; recovery duration is a separate target. Never report the RPO as achieved from a manual snapshot test.

## Prerequisites and secrets

Use Node 24 with `npm ci --ignore-scripts --prefix experiments/backend` from the repository root. `service_backup.mjs` uses the pinned PostgreSQL driver in that lockfile. Set protected environment variables `HISAAB_OPERATIONS_DB_URL` (a direct operations connection with TLS and the required private-schema grants) and `HISAAB_SERVICE_BACKUP_KEY` (64 hexadecimal characters representing a separate random 256-bit key). Keep credentials, encryption keys and archives outside Git and separate from the database provider. Never paste secret values into commands, CI logs or issue bodies.

A service archive contains canonical finance/profile snapshots, operation receipts and deletion tombstones. It does not contain database roles/migrations, Auth identities/provider configuration, sessions, device keys, app PINs or signing material. Versioned migrations rebuild the schema. Verified Auth user UUID mappings must be recovered separately before restoring financial data; active sessions are deliberately invalidated.

## Capture and verify

With the protected environment already set, run:

```shell
node supabase/operations/service_backup.mjs backup <new-private-file.hisaab-service>
node supabase/operations/service_backup.mjs check <private-file.hisaab-service>
```

Capture uses one repeatable-read transaction. The file is AES-256-GCM authenticated and created exclusively; an existing archive is never overwritten. The check authenticates it and exits unsuccessfully for a checkpoint older than one hour. Copying a file to another folder on the database host is not independent recovery.

Before enabling real accounts, connect a scheduler with sufficient margin below 60 minutes, authenticated independent encrypted storage, a separately retained current deletion register and an external freshness alert. Measure the age of the latest successfully uploaded and authenticated checkpoint, not merely the scheduled start time. Keep the key recoverable offline. Define deletion-aware retention so every private backup copy expires within the approved 30 days and revoked owners cannot be resurrected from an older snapshot. Document every actual archive location and its deletion/restore evidence.

## Recover into an empty service

1. Stop application writes and isolate the incident. Preserve device records and original operation identities. Do not erase an installation to bypass an epoch or signing mismatch.
2. Rebuild the reviewed schema and server engine in a clean target. Recover verified Auth UUID mappings and required provider configuration through the separate identity procedure. Do not restore sessions.
3. Obtain the latest independent revocation archive as well as the selected finance checkpoint. Authenticate both, confirm freshness and preserve their evidence privately. A database disaster must not make the most recent deletion requests disappear.
4. Set the protected connection/key for the clean target, then run:

```shell
node supabase/operations/service_backup.mjs restore <checkpoint.hisaab-service> <current-revocations.hisaab-service>
```

Restore requires an empty canonical target and identity mappings; it applies the union of checkpoint/current tombstones, skips revoked owners, retains exact snapshots/receipts and increments restored epochs. Stale checkpoints are rejected by default. The transaction rolls back on failure. Do not bypass the age check or empty-target condition to claim a successful drill.

5. Verify exact balances/history, receipt deduplication, revoked-owner denial and epoch behavior using synthetic accounts first. Devices must freshly authenticate and explicitly reconcile their preserved local copy; they must not silently advance a cursor across recovery. Enable writes only after the hosted checks pass.
6. Record checkpoint time, independent-upload completion, detected incident time, recovered consistency, achieved RPO and recovery duration. Store evidence without secrets or real financial records. Repeat a clean-target drill after recovery/protocol changes.

## Deletion worker

`schedule-purge.sql` is a proposed hosted Cron registration, not an applied job. Inspect its permissions and schedule during rollout. Immediate revocation/active data removal occurs in the account-deletion transaction; the worker deletes the Auth identity after the 30-day deadline and keeps a minimal tombstone to prevent resurrection. An independently retained revocation/backup-retention process remains necessary. A local test with an advanced timestamp is not 30 days of operational evidence.

## Verification

`node experiments/backend/canonical-sync-test.mjs` checks real PostgreSQL restoration, exact snapshot/receipt retention, age/tamper/wrong-key rejection, epochs and tombstone application. `node experiments/backend/edge-http-test.mjs` checks the actual Deno handler with synthetic localhost Auth/PostgREST adapters. Neither test contacts or reconfigures the hosted service.
