# ADR 0003: Reuse unchanged owner snapshots in service recovery

Status: implemented and tested locally; hosted operation remains gated. Date: 2026-12-02.

## Decision

The volume assessment showed that downloading every owner's complete state every 15 minutes exceeds the zero-budget pilot's egress allowance as history/photos grow. Publish an encrypted manifest referencing independently encrypted owner snapshots. Copy a complete owner state and its receipts only when that owner changes or its retained copy needs refresh. This is changed-owner recovery, not transaction-log replication.

```mermaid
flowchart LR
  DB[Repeatable-read metadata] --> C[Changed owners and all their receipts]
  C --> O[Encrypt, upload, authenticate readback]
  P[Previous verified owner objects] --> H[Check object identity and size]
  O --> M[Encrypted complete manifest]
  H --> M
  M --> A[Conditional latest marker]
  A --> R[Verify every component and compose full snapshot]
  J[Independent current revocations] --> S[Empty-target restore with fresh epoch]
  R --> S
```

## Boundaries and invariants

- Capture owner UUID, canonical cursor, restore epoch and exact receipt count in one repeatable-read read-only transaction. The existing receipt primary key begins with owner UUID. Receipt-only review results advance the count even when the state cursor stays unchanged. Selected states, receipts and deletion register come from that same transaction snapshot.
- Metadata fingerprints rely on command-only mutation: accepted state changes increment cursor; receipts are immutable/additive; restore changes epoch. A regressed cursor/count in the same epoch or a lower epoch fails closed. An old owner disappearing requires its deletion record. Deleted-owner payloads cannot be refreshed.
- Each changed owner object contains its bound metadata, exact state and complete accepted/review receipts. Owner UUIDs remain inside encryption; object names use random IDs and capture times. Authenticated root references bind project, capture/expiry, marker, hash, ETag, compressed size and plaintext size. Composition is bounded and rejects owner substitution, duplicates and missing/corrupt objects.
- Upload/read back/authenticate new objects before publishing the root. Reused objects receive HEAD identity/size checks. HEAD cannot prove later silent bit integrity; periodic full verification and every recovery download authenticate all bytes. An encrypted latest marker advances with conditional compare-and-swap. Partial/competing publication cannot advertise incomplete work or overwrite a newer marker.
- Refresh unchanged owner objects after seven days. Root and owner objects expire 29 days from their individual capture times, and both prefixes are swept with verified absence. Provider lifecycle is an independent fallback. Control/journal records do not inherit financial expiry. Retained historical manifests are not a promise that every old component remains available for the manifest's whole lifetime; the current advertised checkpoint is the supported restore point.
- `refresh` recaptures all current owners without resetting the pointer, bypassing rollback checks or renewing deleted data. Use it after diagnosing object loss while the authenticated root/source remain available. A missing/unverifiable control root still needs incident handling; do not delete control records to silence a failure.
- Read legacy full archives and old encryption envelopes. First segmented publication compares legacy owner metadata to detect rollback and takes a complete new owner baseline. Once migrated, refuse a full-format publication over the segmented head; stop old workers and deploy the complete reviewed operations package together.
- Full verification composes the original service snapshot format. Restore retains existing empty-target, verified Auth UUID mapping, current independent revocation and fresh independently allocated epoch requirements. Sessions are never restored.

## Incident time and readiness

RPO measures synchronized data at risk at the incident. It is distinct from time spent recovering. An explicitly supplied verified UTC incident time can validate a retained checkpoint for a restore performed later. It must be plausible and within one hour of the checkpoint; future/contradictory times and genuine RPO misses fail. Current revocation exports still need to be fresh now.

Incident recovery reports `recovery-ready` with the live checkpoint status retained separately. The live health command always checks actual current age and remains overdue when appropriate; incident configuration cannot turn it green. Use incident configuration only in the recovery shell and clear it afterwards.

See [operator runbook](../../../supabase/operations/README.md), [capacity comparison](../../feasibility/pilot-capacity.md) and the [source-bound checkpoint](../../feasibility/changed-owner-recovery-checkpoint.json). Local tests do not establish hosted identity restoration, provider compatibility/retention, free-tier capacity, an achieved one-hour RPO or native-device recovery. Larger ordinary sync/photo payloads remain a separate limit.
