# Pilot data-volume assessment

Measured 2026-12-02 against the committed shared engine and real local PostgreSQL 17.12. **The current full-snapshot recovery worker does not establish a sustainable 50-user zero-budget service as records/photos grow.** This is a volume assessment, not hosted load, availability or native performance acceptance.

## Measured fixtures and extrapolation

All three fixtures have 50 synthetic owners. Financial templates come from the real command interpreter. Receipts use 32-character hex IDs and model storage volume, not replay acceptance. Photo cases use unique valid 120px high-entropy PNGs as a stress input; these are not typical camera-photo predictions. Names/history are fictional and never enter the app's real vaults.

| Fixture | Movements/user | People/user | Photos/user | Canonical storage MB | Full backup GB/30 days | Changed client sync GB/30 days | Retained archives GB |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| light | 30 | 3 | 0 | 0.85 | 3.200 | 0.078 | 0.328 |
| established | 300 | 10 | 2 | 13.48 | 46.234 | 1.460 | 18.452 |
| photo-heavy | 1000 | 20 | 11 | 73.61 | 193.751 | 6.552 | 90.494 |

`Canonical storage` includes spaces, receipts, indexes and TOAST only; it excludes Auth/system/project overhead. PostgreSQL socket bytes are measured around the exact repeatable-read capture, before worker compression/encryption. Backup projection assumes one full capture every 15 minutes for 30 days at the measured dataset size. Retained archive size assumes 29 days of full compressed encrypted captures. Raw snapshots/database clusters are ignored local fixtures; committed evidence contains only aggregate metrics and source hashes.

Client sync projection assumes two separate single-command flushes/day/user across two devices: matching-cursor preflight omits its state, then the final pull and second device each download one changed snapshot. It excludes coalescing, TLS/network overhead, unchanged polls, retries, Auth, journal/object-store operations and regional service billing differences. This is a defined scenario, not a prediction of user behavior. Actual dashboard usage must confirm billing boundaries. [Exact measurements, assumptions and source hashes](pilot-capacity-results.json).

Supabase's currently documented Free allowance is 5 GB uncached egress. Cached egress has a separate allowance; private canonical responses cannot simply claim that as another 5 GB finance budget. Database/shared-pooler downloads count toward egress. Compressing only after capture reduces archive traffic, not the database download. [Pricing](https://supabase.com/pricing), [egress definitions](https://supabase.com/docs/guides/platform/manage-your-usage/egress).

Even the light case leaves unmeasured services/retries inside its remaining allowance. The established fixture exceeds the entire allowance from backup traffic alone. The photo-heavy fixture also exceeds it through the assumed ordinary changed-state downloads. A small physical database therefore does not prove operational capacity.

## Engineering work before rollout

Use changed-owner or incremental recovery with a verified baseline, complete receipt coverage, authenticated publication/readback, current independent revocations and a fresh restore generation. Detect receipt-only review results as well as accepted-state cursor changes. Refresh referenced objects before retention expiry and prove interrupted/concurrent publication and clean-target restoration. Keep the one-hour RPO target; reducing frequency beyond that bound is not a solution.

Measure normal sync separately and review incremental transport/private-photo separation when growing datasets require it. Preserve the single financial interpreter, exact operation identities, offline intent and restore compatibility. Quota monitoring and an enrollment stop must protect existing records; no funding/billing activation or silent data pruning is authorized.

Independent destination/runtime/monitor selection is still open. In particular, the current strict S3 adapter requires GetBucketVersioning; Cloudflare R2 currently lists that operation as unimplemented. Do not describe R2 as verified compatible or disable the retention check generically. A provider-specific adapter needs documented retention semantics and actual negative-control/restore tests. [R2 compatibility](https://developers.cloudflare.com/r2/api/s3/api/).

## Reproduce

```shell
npm ci --ignore-scripts --prefix supabase/operations
npm ci --ignore-scripts --prefix experiments/backend
node experiments/backend/pilot-capacity.mjs
```

Use pinned Node 24.21.0 and the reviewed generated engine. This launches only a synthetic local cluster on port 56445 and stops it afterwards; no hosted accounts/resources are created. The separate canonical/HTTP contract suites own financial, authorization and restore correctness. This report does not replace them or the pending hosted/phone gates.
