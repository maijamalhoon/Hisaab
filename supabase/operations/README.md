# Service recovery operator runbook

The source includes changed-owner encrypted recovery, a conditional manifest publisher, S3 adapter, retrying worker, independent health command and nonrepeating restore-generation registry. A dedicated empty B2 bucket and restricted credential now pass live private-access preflight. **No scheduled capture, independent alert delivery or hosted restore drill is provisioned. The one-hour RPO is not achieved yet.** Identity-provider recovery and hosted acceptance of the independent deletion journal remain required before real-user rollout.

The approved free route is B2 archives + Cloudflare Workers/D1 control + an isolated Vercel scheduled capture job. The explicit B2/D1 archive transport now connects full/changed-owner publishers to exact Native API file versions, authenticated encrypted references and primary atomic D1 head/generation. B2 is not an unversioned S3 destination. Every other transport retains the original S3 versioning rejection. [ADR 0005](../../docs/architecture/adr/0005-b2-version-aware-archives.md) records the protocol and remaining gates.

The private B2 bucket, scoped DPAPI-protected writer and earlier lifecycle fallback are saved with unchanged zero-dollar caps. A live disposable encrypted test passed two exact-version downloads after hiding and verified deletion of all three versions; subsequent complete inventory was empty. No financial data or production healthy head was written. The independent Free D1 control service is deployed with an initialized encrypted journal and initial CPU/role/identity evidence. Production capture, independent monitoring, physical-copy retention and hosted restore acceptance remain pending. [Observed setup](../../docs/delivery/hosted-recovery-2026-12-03.md).

For the explicit combined driver set HISAAB_ARCHIVE_DRIVER=b2-d1, HISAAB_B2_ACCOUNT_ID, HISAAB_B2_BUCKET_ID, HISAAB_B2_KEY_ID, protected HISAAB_B2_APPLICATION_KEY and HISAAB_B2_MODE=writer only for capture/retention. Inspection/restore uses a distinct scoped reader key. Also configure HISAAB_CONTROL_ENDPOINT, HISAAB_CONTROL_REGISTRY_ID, stable HISAAB_RECOVERY_ID, protected HISAAB_ARCHIVE_CONTROL_TOKEN and HISAAB_ARCHIVE_CONTROL_ROLE (archive for capture; monitor for inspection; operator only for restore-generation allocation). Preserve the separate stable HISAAB_SERVICE_BACKUP_KEY outside the database and Git. The journal uses its own existing role token and encryption key. Unknown drivers fail without fallback. D1 references contain capture time plus opaque object-name hash; expired metadata is swept even if provider lifecycle already removed the file. Do not give apps/browser clients these credentials.

The S3 settings below remain for the original strictly unversioned path. Do not point them at B2 or override its versioning check.

## Install and protect configuration

The owner-only database preflight helper accepts the existing Hisaab database
password through masked local input, checks the exact project session-pooler
over verified TLS and a read-only transaction, and saves the verified operator
credential using current-user DPAPI outside Git. It has no migration/reset or
runtime-deployment action. A failed or interrupted check preserves existing data
and credentials. Never paste the database password into chat.

The separate [empty-pilot rollout runbook](../../docs/delivery/database-rollout-runbook.md)
covers an authenticated encrypted PostgreSQL preimage, isolated local restore,
exact migration rollback, and atomic application of the two reviewed pending
migrations. It does not enable client sync, deploy Edge or install the operator
credential into runtime. Local copies/DPAPI alone do not prove independent escrow
or hosted disaster recovery.

The owner chose an independent password-manager secure note for recovery-key
escrow. `recovery-note.ps1 -Action Prepare` exclusively creates a distinct archive
key under current-user DPAPI and validates existing journal/checkpoint keys.
`-Action SaveAndVerify` requires the owner's interactive console: it reveals the
recovery JSON locally, asks for a masked readback from the saved note, and records
only a non-secret receipt after exact verification and explicit owner attestation.
Redirected/agent/CI reveal is rejected before decryption. Existing or corrupt
keys are preserved on retries. This receipt is owner save/readback evidence,
not a physical disaster restore or a retention proof. No secret belongs in chat.
`-Action VerifyReceipt` revalidates the non-secret receipt against the currently
protected keys and stable project/registry before any subsequent runtime setup.
A missing or mismatched receipt fails without revealing or replacing keys.
If the owner already saved the note, `-Action VerifySavedNote` checks that saved
block without revealing it again. Paste the entire JSON from the first opening
brace to the final closing brace, then finish with a blank Enter (normally Enter
twice after pasting). Masked multiline input accepts formatting/terminal line
wraps and the original BEGIN/END markers. Fixed mismatch messages permit retries;
single keys/titles, partial or foreign notes cannot create a receipt. Confirm
`SAVED` only after the full block matches. Key material is unchanged by failed
verification attempts.

Use Node **24.21.0**, then run from the repository root:

```shell
npm ci --ignore-scripts --prefix supabase/operations
npm test --prefix supabase/operations
```

The operations package owns its pinned `pg` and S3 SDK dependencies; it does not depend on the experimental backend package. Keep configuration, recovery keys and archives outside Git. Do not place credentials in command arguments, CI output or issue bodies.

Protected environment variables:

| Variable | Purpose |
| --- | --- |
| `HISAAB_OPERATIONS_DB_URL` | TLS database connection, limited to reading canonical recovery tables and executing the narrow deletion finalizer; restore needs a separately authorized connection |
| `HISAAB_SERVICE_BACKUP_KEY` | Independent 256-bit key, 64 hex characters; preserve a protected offline copy |
| `HISAAB_RECOVERY_ID` | Stable 3–63 character lowercase project identity; binds archive objects and control records |
| `HISAAB_ARCHIVE_BUCKET` | Dedicated private, never-versioned S3 bucket with no unrelated content |
| `HISAAB_ARCHIVE_REGION` | Actual provider region |
| `HISAAB_ARCHIVE_ENDPOINT` | Optional HTTPS endpoint for a separately verified compatible S3 service |
| `HISAAB_ARCHIVE_ACCESS_KEY_ID`, `HISAAB_ARCHIVE_SECRET_ACCESS_KEY` | Scoped archive credentials |
| `HISAAB_REVOCATION_KEY` | Separate stable 256-bit journal key, 64 hex characters; never replace with a new key to recover access |
| `HISAAB_JOURNAL_BUCKET`, `HISAAB_JOURNAL_REGION`, optional `HISAAB_JOURNAL_ENDPOINT` | Dedicated private, never-versioned independent journal destination; HTTPS required |
| `HISAAB_JOURNAL_ACCESS_KEY_ID`, `HISAAB_JOURNAL_SECRET_ACCESS_KEY` | Journal-specific scoped credentials; never embed in the mobile app |

The writer needs Get/conditional Put on snapshot/owner objects and the latest marker, Delete only on `snapshots/` and `owners/`, scoped List and GetBucketVersioning. The independent monitor needs marker read and versioning inspection; full verification also needs root/owner reads, not the database URL or write/delete permission. The restore-generation object needs conditional-write access only during recovery. Never delete or roll back that registry. Restrict bucket/versioning configuration changes separately from routine credentials.

The adapter rejects versioning-enabled **and versioning-suspended** buckets. Normal deletes on those buckets can leave old object versions. An endpoint with an unsupported versioning query fails closed; do not silently override it. Compatibility, provider retention and private access must be checked on the actual chosen service. This source does not select, purchase or provision storage. [S3 versioning](https://docs.aws.amazon.com/AmazonS3/latest/userguide/Versioning.html), [conditional writes](https://docs.aws.amazon.com/AmazonS3/latest/userguide/conditional-writes.html).

## Provision the independent revocation journal

Deploy the reviewed `20261202114456_independent_deletion_journal.sql` migration with the matching Edge function. Legacy client-callable canonical read/deletion RPC grants and obsolete direct profile/register/actor access are removed; verified owner/session reads and deletion finalization are service-only. Never turn the app's sync readiness flag on before the journal gate is working.

Set the stable project identity and journal variables above in protected Edge secrets and worker configuration. Preserve the journal independently of database snapshots. The Edge identity has Get/conditional Put on `hisaab/<id>/revocations/`, Get on `hisaab/<id>/revocation-journal.hisaab-service`, GetBucketVersioning, and prefix-scoped ListBucket permission where needed for genuine missing-object responses. It needs no Delete permission. The operator identity additionally needs List for verified exports and Put on the identity marker for initial provisioning. The backup worker only needs journal reads/list/versioning inspection. Do not apply archive expiry to the minimal revocation register or its marker.

For a **new, reviewed empty journal** only:

```shell
node supabase/operations/recovery_worker.mjs initialize-journal
```

This conditionally creates and authenticates a project-bound identity marker. Requests never initialize storage automatically. Missing/corrupt markers, wrong keys, access denial and outages fail closed. A new bucket/project prefix must not replace an existing register: confirm the intended destination and preserve every existing revoke before infrastructure changes. Journal key/project identity are stable; rotation requires an explicit reviewed migration, not changing an environment variable.

Deletion first authenticates the owner and live session, writes an opaque HMAC-named encrypted minimal tombstone, and authenticates readback. Only then can SQL finalize the request, revoke sessions and remove active copies. Lost responses/retries keep the original deadline. The journal is checked without negative caching before every financial read/write; ordinary access failures do not disclose records. A verified deleted status includes the authenticated owner ID and deadline, allowing connected apps to clear their own records/photos/outbox/reminders and block old backup restoration. A verified secure marker is written before native cancellation; a deleted SQL vault also blocks restart when a secure-marker write was interrupted. Reopening/closing retries key, database and SQLite sidecar removal after the handle is closed. Expired/unverifiable sessions retain their sealed device copy; offline devices and user exports cannot be recalled remotely.

If SQL fails after the journal write, access is already revoked. Subsequent requests retry finalization. Before each periodic backup, the worker also exports/authenticates the current journal and atomically retries the narrow finalizer for all tombstones, so completion does not depend on a device staying connected. The database worker role must have only the necessary canonical SELECT grants and EXECUTE on `public.hisaab_finalize_account_deletion(uuid,timestamptz)` plus its private implementation/schema access; do not give it general financial mutation rights. A failed journal read or finalization blocks checkpoint publication and triggers the normal retry/health path. Hosted supervisor, credentials and outage recovery still require a drill.

The [pilot volume assessment](../../docs/feasibility/pilot-capacity.md) demonstrates why full 15-minute snapshots cannot be called sustainable as the zero-budget cohort grows. Changed-owner recovery is now implemented and measured below; this does not establish hosted/free-tier acceptance. Cloudflare R2 currently does not implement GetBucketVersioning, so this strict adapter is not verified compatible with it; do not disable that check generically.

## Publish and independently monitor

```shell
node supabase/operations/recovery_worker.mjs backup
node supabase/operations/recovery_worker.mjs serve
node supabase/operations/recovery_worker.mjs health
node supabase/operations/recovery_worker.mjs verify
```

`backup` first reads compact owner UUID/cursor/epoch/receipt-count metadata in a repeatable-read transaction. Only changed or seven-day-old owner copies fetch full financial/profile/photo state and complete receipts, from that same snapshot. Receipt-only review results also count as changes. Owner history cannot move backwards without a fresh restore epoch; disappearance requires a deletion record, and revoked data cannot be refreshed.

Each changed owner is compressed/AES-GCM encrypted under a new opaque object name, uploaded conditionally, read back and authenticated. Reused objects receive HEAD ETag/size checks. An encrypted manifest references the complete current owner set and deletion register; it is read back/validated before the latest marker advances conditionally. An interrupted/corrupt run cannot advertise a new healthy checkpoint. Concurrent older runs cannot overwrite a newer marker. First migration from a legacy full archive checks its owner history and takes a complete new baseline. Stop old workers and deploy the complete operations package together; a segmented head cannot be downgraded through the old publisher.

`refresh` forces a complete owner refresh using the same history/deletion checks. After diagnosing a missing/replaced owner object with the authenticated root and source still available, run:

```shell
node supabase/operations/recovery_worker.mjs refresh
```

It preserves the control pointer and restore-generation register. Do not delete/reset them to force a new baseline. Missing/corrupt control roots require incident handling. [ADR 0003](../../docs/architecture/adr/0003-changed-owner-recovery.md) owns the component boundaries.

`serve` starts immediately and repeats 15 minutes after success. Failures retry after 30/60/120 seconds, capped at two minutes. Run it under an always-on process supervisor with protected configuration and restart-on-failure. Request/database timeouts bound stuck operations. An owner's sleeping PC or a best-effort GitHub schedule is not the sole production recovery service.

Run `health` **from an independent monitor**, at least every five minutes, with alert delivery tested. It authenticates the small marker and checks actual capture age and the last verified retention sweep. It returns exit **0 healthy**, **2 warning at 45 minutes**, **1 overdue beyond 60 minutes or failed validation**. It does not download the full finance snapshot. `verify` downloads/authenticates every root/owner component and composes the full snapshot; run it periodically and before recovery. HEAD checks detect changed object identity, not all silent corruption. A valid marker alone cannot detect later archive-object damage; never describe marker health as a full restore drill. No alert recipient/service is configured by these tools.

New archive envelopes are compressed v2; reading authenticated uncompressed v1 remains supported. Decompressed data is bounded at 512 MiB. Raw snapshots, signing material, PINs, database keys and sessions are never logged. Worker output includes only checkpoint/status/size and operational counts.

The composed snapshot includes canonical finance/profile data, inline selected photos, all owner receipts and deletion tombstones. Measure actual compressed size and **upload plus readback** traffic before choosing the pilot cadence. The 15-minute default gives freshness margin, not a free-tier capacity promise. Identity records, Auth configuration, sessions and secrets are excluded; verified identity UUID recovery is a separate required procedure. [Supabase backup coverage and off-site guidance](https://supabase.com/docs/guides/platform/backups).

## Retention and deletion boundaries

Archive expiry is **29 days from the original capture**, not upload time. Each successful publication removes expired objects under both `snapshots/` and `owners/` and checks their absence through HEAD. Unchanged owners refresh after seven days so the current checkpoint does not depend on near-expiry copies. Unknown object names fail the sweep. Apply a provider lifecycle deadline of at most 29 days to both financial prefixes as an independent fallback; separately verify physical-copy/version/replication retention. The worker cannot enforce retention after it stops or loses credentials. The monitor alerts on stale sweeps, but cannot itself delete. Do not apply financial expiry to control/journal records. Historical manifests can outlive an earlier referenced component: only the current verified checkpoint is advertised as a restore point, not every retained root as an independent 29-day historical backup.

Latest-marker and restore-generation records contain no financial records; snapshots, operator downloads and any provider-held copies still need inventory and expiry evidence. Deletion-aware 30-day retention is **not proved** by a synthetic clock test. A separately current revocation journal must survive deletion after a checkpoint; periodic snapshot tombstones do not establish that guarantee. The journal-first handler and periodic finalization retry are implemented locally. Hosted journal durability, provider retention and the all-copy purge drill remain open.

## Recover into an empty service

1. Isolate the incident and stop writes. Preserve device databases and original operation identities. Rebuild reviewed migrations/Edge source in a clean target. Recover verified Auth UUID mappings and provider configuration separately; do not restore sessions.
2. Record the verified incident time in protected `HISAAB_INCIDENT_AT` as UTC ISO text, for example `2026-12-02T12:00:00Z`, **only in the one-off recovery shell**. Leave it unset for ordinary operation and clear it after recovery. RPO is checkpoint age at the incident, not the hours spent restoring. A retained checkpoint can be older than one hour now if it was within one hour at the verified incident; expiry, future-time and genuine RPO failures remain enforced. `health` still measures current age and cannot be made green by this setting. Recovery inspection instead reports `recovery-ready` and retains `liveCheckpointStatus` separately.

Authenticate every component, compose the original full snapshot and obtain a private local encrypted copy:

```shell
node supabase/operations/recovery_worker.mjs verify
node supabase/operations/recovery_worker.mjs download <new-private-checkpoint.hisaab-service>
node supabase/operations/recovery_worker.mjs allocate-epoch
```

3. `allocate-epoch` conditionally advances an authenticated counter outside database snapshots and returns a fresh integer. Put that value in protected `HISAAB_RESTORE_EPOCH` for this attempt. Do not reuse it, guess `old + 1`, or restore the registry from an old backup. An interrupted attempt burns its number; allocate again before another attempt. Lost archive responses can also burn numbers safely. Preserve the registry during infrastructure changes.
4. Export the **current independent journal**, not just the finance checkpoint's tombstones, while writes remain stopped:

```shell
node supabase/operations/recovery_worker.mjs download-revocations <new-private-current-revocations.hisaab-service>
```

The command authenticates the identity marker and every tombstone/key association, then writes an exclusively created private file encrypted with the service backup key. Missing/wrong configuration fails closed. Restore requires a current export within one hour; re-export immediately before enabling the recovered service. Retain the same independent journal and gate on the new deployment so deletions after the export cannot be resurrected.
5. With a separately authorized target connection and key in protected configuration:

```shell
node supabase/operations/service_backup.mjs restore <checkpoint.hisaab-service> <current-revocations.hisaab-service>
```

Restore requires empty canonical spaces **and receipts**, valid checkpoint/epoch and verified identity mappings. It unions revocations, skips revoked owners, preserves exact projections/receipts, applies the allocated fresh epoch and invalidates sessions in one transaction. Future timestamps are rejected even when an operator explicitly allows an old checkpoint in code. CLI restoration enforces RPO at the explicitly verified incident time, or current time when unset. The independent revocation export must always be current now; incident time never makes old revocations acceptable. Missing identities and failed inserts roll back the whole restore.

6. Verify balances/history/photos/receipts, revoked-owner denial and device epoch reconciliation with synthetic accounts first. Reauthenticate devices and reconcile preserved local copies using original operation identities. Record checkpoint time, completed upload/readback, incident time, achieved RPO and recovery duration. Open writes only after hosted checks pass.
7. Inventory/delete private local downloads and observe every provider copy's retention. Repeat a clean-target drill after recovery/protocol changes.

## Local manual backup

`service_backup.mjs backup <new-file>` and `check <file>` remain available. They create exclusively and authenticate files locally. Copying the file to another folder on the database host is not independent recovery. Manual restore also requires the independently allocated epoch and current revocations described above.

## Verification and rollout

`npm test --prefix supabase/operations` exercises compression/v1 compatibility, tamper/wrong-key rejection, capture-age warnings, failed/corrupt/slow upload, concurrent publication, retention deletion verification, nonrepeating epochs and worker retry behavior. Changed-owner tests additionally cover unchanged reuse without payload downloads, receipt-only changes, weekly refresh/expiry, missing/replaced objects, explicit repair, source rollback/disappearance, legacy migration, competing publication and incident-time RPO versus strict live health. Journal tests additionally cover encryption, stable deadlines, concurrent revokes, missing/corrupt identity markers, wrong key/project, substitutions and storage outage denial. It also runs the actual S3 SDK against a synthetic local HTTP service for signed requests, conditional operations and paginated cleanup; production endpoints require HTTPS. This is not a hosted object-store acceptance test.

`node experiments/backend/canonical-sync-test.mjs` checks real PostgreSQL exact restoration, occupied-target/stale-time/epoch denial, unmapped-identity rollback, sessions and tombstones. It also exercises metadata/payload consistency while another database connection commits, composes exact history/receipts and restores with independent revocation/fresh epoch. `edge-http-test.mjs` exercises the Deno handler with synthetic local identity adapters. CI installs the independent operations lockfile and runs these checks with pinned Node.

Hosted rollout still needs a zero-cost independent destination/runtime/monitor choice, least-privilege grants, tested lifecycle/alerts, identity recovery and hosted current-revocation/rollback acceptance. `schedule-purge.sql` remains an unapplied hosted Cron proposal for the SQL 30-day purge worker. No dashboard configuration or deployment is performed by this source change.
