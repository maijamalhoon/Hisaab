# Hosted recovery setup — 2026-12-03

This records observed setup, not a working backup/recovery service. No financial
data has been uploaded. Supabase remains the live identity/financial authority.

## B2 dashboard

The owner created a Backblaze account using their own email/password. Opening
the sign-in URL reached its signed-in B2 Buckets dashboard. Created exactly one
dedicated bucket:

| Setting | Saved/read-back value |
| --- | --- |
| Bucket | `hisaab-dbabgqndqrfsjusljmmo-recovery` |
| Bucket ID | `56292af1efb93aa5a822041a` |
| Endpoint | `s3.us-east-005.backblazeb2.com` |
| Access | Private |
| Provider encryption | Enabled |
| Object Lock | Disabled |
| Current files/size/snapshots | 0 / 0 bytes / 0 |

Saved/reopened custom lifecycle rules for exactly
`hisaab/dbabgqndqrfsjusljmmo/owners/` and
`hisaab/dbabgqndqrfsjusljmmo/snapshots/`: **26 days upload-to-hide, 1 day
hide-to-delete** for both. This earlier fallback leaves room for daily rule
processing and fresh-upload delay. It does not prove physical-copy erasure or a
30-day ceiling. Actual all-version deletion, lifecycle behavior, provider-copy
retention and operation after worker outage remain gates. The selected stable
recovery identity is `dbabgqndqrfsjusljmmo`; preserve it through future migration.

Caps & Alerts showed existing **$0.00** daily storage/download caps, **10 GB**
storage and **1 GB** daily download. Class B/C limits were **2,500 calls/day**
each, with owner email alerts selected. Caps were not increased. No payment/card,
paid plan, replication or Event Notifications was enabled.

The owner reported generating the Master Application Key; only its public key
ID/name/capabilities were shared. Its unrestricted scope, key-management and
retention/bucket mutation rights are unsuitable for runtime. No secret was
requested in chat, consumed by an operation or committed. No normal scoped
runtime key has been verified. Prepare a dedicated account/bucket/prefix-bound
credential through a protected owner workflow before any upload/deployment.

## Source and CI

An owner-run helper reached B2 authentication successfully, then stopped while
constructing the private-bucket request, before recording a creation intent.
No scoped key was created by that attempt. Diagnostic status reported
`System.FormatException` with no bucket response/HTTP status. The same local
Authorization parser failure was reproduced using a synthetic opaque Native
token containing colon/padding. The helper now rejects whitespace/control
characters and bounds that token, then sends the provider-defined raw header
using PowerShell's dedicated header-format option. HTTPS/certificate validation,
redirect rejection and scope checks stay enabled. Eight focused Windows groups
pass, including five bucket-failure variants and unsafe token rejection. This
is a diagnosed local transport problem, not evidence of a public/wrong bucket.
Actual bucket API compatibility and scoped-key creation still require owner
retry. The master secret was not persisted.

Checkpoint `af25fe3` passed the complete
[CI run 47061526455](https://github.com/maijamalhoon/Hisaab/actions/runs/47061526455),
including 181 Flutter tests, 39 Node operations tests, PostgreSQL/Edge contracts
and Android release verification. The follow-up preflight also recognizes the
provider's explicit replication read-authorization envelope and requests its
read-only replication/lifecycle capabilities. Unknown/filtered replication
settings still fail; S3 rejection of versioned/suspended/unsupported storage stays.

The independent [control Worker/client source](../../recovery/control/README.md)
now connects the encrypted journal through an explicit D1 driver in both Node
operations and the Deno Edge gate. Eleven Worker groups and eight client/journal
groups exercise actual local SQLite, registry binding, permissions, crypto,
concurrency and failure behavior. The integrated suite passed 66 local Node
tests before the additional opaque-token case, plus frozen-lock Edge typecheck
and all four Deno HTTP groups on the legacy S3 path. The new focused owner-helper
suite passes eight cases. No control service is deployed. B2 archive-reference
integration, Vercel schedule, independent monitor,
current-revocation restore, production keys and measured free capacity remain
unfinished. Auth/sync readiness flags remain false.
