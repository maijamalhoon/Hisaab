# Pilot data-volume assessment

The later [versioned-wire sample](versioned-wire-results.json) measures private
photo reuse, masked server computation, exact deltas and unchanged polls on one
local fixture. It does not replace the 50-user model below or prove hosted free
capacity. A revised pilot assessment must include derived wire-state duplication,
up to 2 MB of delta storage per owner, asset bootstrap, retries, HTTP/TLS overhead
and actual provider usage before admitting or expanding testers.

Measured 2026-12-02 against the shared engine and real local PostgreSQL 17.12. **Changed-owner recovery substantially reduces repeated database downloads.** It does not establish hosted load, availability, native performance or unconditional zero-budget acceptance for 50 users.

## Before and after

All fixtures have 50 synthetic owners. The financial template uses the real command interpreter. Receipts use 32-character hex IDs and model storage volume, not replay acceptance. Unique valid 120px high-entropy PNGs stress photo bytes; these are not typical camera-photo predictions. Names/history are fictional and never enter real app vaults.

| Fixture | Movements/user | Photos/user | Full backup GB/30 days | Changed-owner backup GB/30 days | Changed client sync GB/30 days | New combined lower bound GB |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| light | 30 | 0 | 3.200 | 0.084 | 0.078 | 0.162 |
| established | 300 | 2 | 46.234 | 1.056 | 1.460 | 2.516 |
| photo-heavy | 1000 | 11 | 193.733 | 4.380 | 6.552 | 10.931 |

PostgreSQL socket bytes are measured around the exact capture transactions, before worker compression/encryption. The report measures a complete owner baseline, an unchanged poll and a receipt-only change to one owner. Unchanged owners transfer only compact metadata; their financial payloads are not downloaded again. EXPLAIN evidence records existing primary-key indexes used by the metadata query. [Exact measurements, source hashes and assumptions](pilot-capacity-results.json).

Monthly changed-owner projection assumes 2,880 polls, 3,000 uncoalesced owner captures (two changes/day/user) and five complete refreshes as a conservative first-month allowance. Actual weekly refresh is needed only when an owner's last retained copy reaches seven days. Measurements hold dataset size fixed; new financial entries can enlarge later snapshots. These are defined scenarios, not predictions of user behavior.

Client sync assumes two separate single-command flushes/day/user across two devices: matching-cursor preflight omits its state, then final pull and second device each download one changed snapshot. Estimates exclude coalescing, TLS/network headers, unchanged client polls, retries, Auth, independent journal operations and regional service billing differences. The object-store body model separately counts actual in-memory adapter Get/Put payloads; it excludes HTTP/HEAD/list response overhead and provider request pricing. Actual hosted dashboard usage must confirm billing boundaries.

Canonical database bytes include only spaces, receipts, indexes and TOAST; Auth/system/project overhead is excluded. Legacy full-archive metrics remain in the JSON as a comparison. Raw snapshots/clusters are ignored local fixtures; committed evidence contains aggregate metrics and source fingerprints only.

## Remaining capacity gates

Supabase currently documents 5 GB uncached egress. Cached egress is separate; private canonical responses cannot claim it as a second finance allowance. Database/shared-pooler downloads count toward egress. Compression after capture does not reduce that database download. [Pricing](https://supabase.com/pricing), [egress definitions](https://supabase.com/docs/guides/platform/manage-your-usage/egress).

The light and established scenarios leave modeled room for other traffic; this is not a hosted capacity pass. In the photo-heavy scenario, ordinary changed client snapshots alone exceed the allowance, and the combined model remains above it despite the backup improvement. Larger sync payloads/private-photo separation therefore remain a separate protocol/capacity task. Preserve the single interpreter, operation identities, offline intent and restore compatibility. Monitor quotas and stop new enrollment before existing records are threatened; no billing activation or silent data pruning is authorized.

Independent destination/runtime/monitor and provider retention still need deployment proof. The strict S3 adapter requires GetBucketVersioning; Cloudflare R2 currently lists that operation as unimplemented. Do not describe R2 as verified compatible or disable the check generically. A provider-specific adapter needs documented semantics and actual negative-control/restore tests. [R2 compatibility](https://developers.cloudflare.com/r2/api/s3/api/).

Changed-owner correctness, refresh/expiry, publication races, source rollback, exact composed restore and independent revocations are recorded in the [recovery checkpoint](changed-owner-recovery-checkpoint.json) and [ADR 0003](../architecture/adr/0003-changed-owner-recovery.md). An achieved one-hour RPO, identity recovery and 30-day all-copy deletion remain hosted acceptance gates.

## Reproduce

```shell
npm ci --ignore-scripts --prefix supabase/operations
npm ci --ignore-scripts --prefix experiments/backend
node experiments/backend/pilot-capacity.mjs
```

Use pinned Node 24.21.0 and the reviewed generated engine. This starts only a synthetic local cluster on port 56445 and stops it afterwards; no hosted accounts/resources are created. The separate canonical/HTTP suites own financial, authorization and restore correctness. This assessment does not replace hosted/phone testing.
