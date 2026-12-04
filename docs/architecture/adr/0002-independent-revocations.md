# ADR 0002: Retain account revocations outside database snapshots

Status: implemented locally; hosted rollout and retention drill gated. Date: 2026-12-02.

## Problem and decision

A finance checkpoint can predate an account deletion. Restoring its database, deletion register and sessions together could reactivate deleted owners. Periodic snapshot tombstones and JWT expiry cannot establish immediate revocation after that rollback.

Keep an independent, encrypted minimal revocation journal in private object storage. Every canonical Edge request verifies identity, then checks this journal before any finance access. Deletion persists and authenticates the immutable tombstone before service-only SQL finalization. A periodic worker retries interrupted finalization before publishing a checkpoint, independently of connected devices.

The shared implementation in `supabase/functions/_shared/revocation_journal.mjs` runs in Deno and Node. Adapters own credentials, HTTP and storage boundaries. The journal contains owner UUID, revocation timestamp and original 30-day deadline, without financial records or photos. HMAC-derived object names hide raw UUIDs. AES-GCM binds ciphertext to project/purpose. Archive and journal keys are separate.

## Invariants and tradeoffs

- A separately provisioned authenticated identity marker is required. Missing/corrupt marker, wrong key/project, unavailable storage or denied access fails closed. A request never creates an empty journal or negatively caches an absent revoke. Changing keys, bucket or project identity requires a reviewed migration preserving existing records.
- Conditional immutable writes and authenticated readback precede acknowledgment. Concurrent retries retain the first revocation and deadline. Failure between journal persistence and SQL completion denies access immediately; subsequent requests and the supervised worker retry finalization.
- Verified owner/session tuples are passed only by the Edge service. SQL rechecks live sessions and local tombstones. Historical client-callable read/deletion RPCs, direct profile/register access, actor execution and column-level profile updates are revoked to prevent bypass after rollback.
- Restore uses a fresh authenticated journal export, unions current revocations and retains the same independent journal gate in the recovered service. Restore generations are allocated from a separate conditional registry and never inferred solely from an old checkpoint.
- A verified owner-bound deleted response clears the connected client's records/photos/outbox/reminders and blocks writes and old backup import. Secure and SQL deleted markers protect restart; key/database/sidecar cleanup retries after close. Ordinary session expiry, outage or a mismatched response must preserve device records. OS cancellation failures remain blocked and retry cleanup.
- Journal availability is now part of sync availability. An outage preserves local intent while cloud operations fail closed. Monitor and test this dependency. Do not add an availability bypass that resurrects revoked owners.
- Minimal tombstones and control markers do not inherit financial archive expiry. Financial archives expire from capture time; actual provider versions, replication, downloads and retention still need inventory and proof.

## Rollout and evidence

Deploy the reviewed migration and matching Edge source, initialize the intended independent journal, grant least privilege and configure the supervised worker/independent monitor. Keep client readiness flags false until hosted negative controls pass. Do not deploy only the RPC revocation migration and leave an older handler serving requests.

Local evidence covers real PostgreSQL denial, idempotent finalization/reconciliation, actual Deno HTTP requests through the real S3 SDK, storage failures, wrong/missing journal identity, rollback with a fresh session and client cleanup. See [checkpoint](../../feasibility/deletion-journal-checkpoint.json) and [operator runbook](../../../supabase/operations/README.md). These checks do not establish hosted JWT/provider behavior, native key erasure, an achieved one-hour RPO, identity recovery or 30-day all-copy deletion.
