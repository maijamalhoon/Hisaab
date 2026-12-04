# Reviewed empty-pilot database rollout

This operator workflow is restricted to Hisaab project dbabgqndqrfsjusljmmo,
the recorded three-, five-, six- or seven-migration baseline and **zero application rows**. It is not
a general production migration or restore tool. The operator credential stays
in current-user DPAPI outside Git and must never become a scheduled-job credential.

## Recovery copy and rehearsal

Use the pinned PostgreSQL 17 client tools from the official vendor archive,
verifying the published SHA-256 and executable signatures first. With the
already-verified operator credential, run:

```powershell
pwsh -NoProfile -File supabase/operations/checkpoint-database.ps1 -PostgresBin '<verified PostgreSQL bin directory>'
```

The snapshot exporter holds one repeatable-read, read-only transaction. Native
pg_dump imports that same exported snapshot; both clients verify the pinned
Supabase CA and hostname. The dump covers hisaab, public, auth and
supabase_migrations. Roles are recorded without password hashes. Native-tool
passwords enter only the private child environment, never arguments or reports.
Dump output stays in memory until encrypted with AES-256-GCM under a distinct
random key; encrypted bytes and the key's DPAPI envelope are created exclusively
in the existing owner-only Operations directory. Missing/corrupt existing keys
are preserved as failures, never replaced to regain access.

Encrypted readback must authenticate. A new loopback-only PostgreSQL cluster
then restores the archive, compares all table row counts/content digests and
the Hisaab definitions, constraints, indexes, policies and client grants. Row
comparison uses a consistent UTC representation; archive integrity additionally
uses SHA-256 and authenticated encryption. The exact two pending migration
files are applied locally, client financial access is checked, and transaction
rollback must reproduce the original inventory. The temporary cluster is
removed only after confirmed shutdown. Interrupted clusters require explicit
operator cleanup; their paths are never treated as broad deletion targets.

Only the encrypted artifact and non-secret receipt survive successful rehearsal.
A failed rehearsal never produces a success receipt. Rehearsal can reuse an
existing encrypted copy with `-ArchiveFile '<absolute protected archive path>'`.
Provider Auth configuration, API keys, storage object bytes, Edge functions,
platform encryption-root keys and provider settings are **not** included. This
is a migration preimage, not completed platform disaster-recovery acceptance.

The receipt declares a 29-day maximum copy lifetime from capture. Local copy
expiry, owner-controlled independent key escrow and hosted all-copy retention
still need operational evidence before real users. A DPAPI envelope on this
computer does not establish independent escrow.

## Atomic hosted application

The approved plan permits the reviewed schema rollout after these checks. Use
only a successful receipt whose encrypted archive is under one hour old:

```powershell
pwsh -NoProfile -File supabase/operations/checkpoint-database.ps1 -PostgresBin '<verified PostgreSQL bin directory>' -ArchiveFile '<absolute verified archive path>' -DeployReviewed
```

The command binds the authenticated copy, successful local rehearsal, exact
migration file hashes and current database inventory. An advisory transaction
lock serializes rollouts. Both pending migrations and their migration-history
records commit together only after RLS, client/legacy-RPC denial, server grants,
zero financial rows and unchanged existing Auth data pass. Any pre-commit
failure rolls back the whole operation. A lost commit acknowledgement is
reconciled using both applied versions and exact saved statements; it never
replays DDL. Changed history, stale copies and unexpected data fail closed.

This does not deploy Edge functions, enable app readiness or configure runtime
credentials. All client financial access remains denied. Complete the journal
gate/Edge configuration and least-privilege scheduled role independently.

## Rollback boundary

The local proof is transactional rollback of the exact pending migrations on
the restored preimage. A pre-commit hosted failure uses the same rollback. After
commit, keep sync flags off and diagnose using the encrypted preimage and
receipt. Prefer an explicitly reviewed forward fix. Do not automatically drop
schemas, restore Auth over live identities, replay old sessions, delete migration
history or replace the independent journal. If a full service restore is needed,
use the current revocation union and independently allocated epoch described in
the recovery operator runbook. Hosted restore and recovery-time acceptance remain
separate gates.

## Verification

`node experiments/backend/database-checkpoint-test.mjs` uses real PostgreSQL to
verify UTC inventory stability, changed/stale preimage refusal, all-or-nothing
failure of the second migration, exact grant denial and lost-ack reconciliation.
The operations suite additionally verifies encrypted identity binding, tamper
rejection, fixed native TLS environments, bounded child output and redaction.
For the three-entry baseline, the reviewed plan is canonical sync plus the
independent journal. For the five-entry baseline, it is only the archive-worker
access migration. The six-entry baseline selects only the atomic device-migration
batch function. Unknown baselines never select a generic SQL file. The role
rehearsal also verifies NOLOGIN/NOBYPASSRLS, exact recovery-only SELECT grants,
client-role isolation and narrow finalizer access before applying the same
atomic rollout protocol. Ordinary read-only operator verification recognizes
the completed seven-entry history. The six-entry rehearsal recreates the known
NOLOGIN archive principal with NOINHERIT, NOBYPASSRLS and its two-connection
limit, verifies migration-RPC denial for clients and that principal, then proves
that transaction rollback removes only the new functions while preserving the
existing restricted role and complete baseline inventory. No runtime password
is copied into the rehearsal.

The seven-entry baseline selects only versioned sync transport. Its fresh
preimage must include the separate trigger-definition digest. Rehearsal verifies
both derived-cache triggers, forced RLS, service-only read/compute/commit/photo
RPCs, archive/client denial and owner-deletion cascade, then rolls back every
column, function, table and trigger to the exact original inventory. Older
preimages retain their original inventory format and remain readable. Read-only
operator checks recognize the completed eight-entry history; another migration
needs a separately reviewed stage. Neither schema nor Edge rollout enables
HISAAB_SYNC_READY or populates the pilot UUID allowlist.
