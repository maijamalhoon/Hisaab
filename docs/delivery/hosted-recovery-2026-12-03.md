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
retention/bucket mutation rights are unsuitable for runtime. The owner later
entered that master secret only into the reviewed hidden local setup prompt.
It was used in memory to authenticate, inspect the bucket and create one scoped
90-day writer key; it was not saved or sent to chat/Git. The new credential is
restricted to the single bucket/project prefix and verified capabilities, with
no key-management, bucket mutation, sharing or retention-bypass rights. It is
stored using Windows current-user DPAPI outside Git.

## Live restricted-key preflight

The read-only inspector opens the scoped DPAPI credential and passes it through
a private local pipe to the real Node B2 adapter, without arguments, environment
variables or plaintext temporary files. Authentication, exact one-bucket/prefix
scope, private access, readable disabled Object Lock/no default retention,
readable absent replication and both saved 26/1-day lifecycle rules pass.

B2 represents absent replication as `{isClientAuthorizedToRead:true,value:null}`.
The provider SDK treats that value as empty configuration; the adapter now
handles that explicit readable absence and still rejects unreadable/missing or
configured replication. No settings were changed to make preflight pass.
[Source-bound non-secret evidence](../feasibility/b2-private-preflight-2026-12-03.json).
The inspector does not upload, delete or read financial objects. Exact-ID
archive readback/deletion, all-copy retention and capacity remain unverified.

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
The owner retry succeeded: scoped-key creation and subsequent Node adapter
preflight passed. The master secret was not persisted.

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
concurrency and failure behavior. The complete local operations suite now passes
69 tests, including two inspection CLI privacy cases and eight owner-helper
groups, plus frozen-lock Edge typecheck and all four Deno HTTP groups on the
legacy S3 path. The control service was not yet deployed at that checkpoint. B2 archive-reference
integration, Vercel schedule, independent monitor,
current-revocation restore, production keys and measured free capacity remain
unfinished. Auth/sync readiness flags remain false.

## Cloudflare Free preparation

The owner completed Cloudflare account signup. The dashboard confirmed account
`02a0dd5f376c0c84afe56d588b826fe3`, Free as the current Workers plan, and an empty
Workers inventory. D1 showed 0/10 databases, hard limits of 5 million rows read
and 100,000 rows written daily, and 5 GB account storage. Created exactly one
empty database `hisaab-independent-control`, UUID
`52a343bf-e1a5-4d48-82d4-bd0e59fdbd4e`; its overview showed zero tables/queries.
No upgrade, billing setup, production tokens, schema or Worker deployment occurred.

Allocated stable independent registry UUID
`656a2090-8e8a-440e-83a9-cf3127cc5a66` in reviewed configuration and a separate
first-initialization SQL file. The deployment bundle dry-run passed. An additional
local workerd/D1 integration group passed identity/missing-setting failures,
roles, concurrent CAS, indexed listings and SQL immutability. This adds real
local runtime coverage, not hosted CPU/quota or recovery acceptance.

The preceding source checkpoint `9eba230` passed all three jobs in
[CI run 47078343151](https://github.com/maijamalhoon/Hisaab/actions/runs/47078343151),
including Windows DPAPI tests, Flutter/contracts and universal Android verification.

## Live independent control service

After the owner authorized the six displayed Wrangler scopes, CLI verification
confirmed the exact owner/account and requested scopes, with no billing/R2/KV/
Pages/zone write permissions. OAuth storage is forced to the Windows OS keyring
without plaintext fallback. The named Hisaab profile is locally directory-bound.

Remote SQL inventory contained only D1's internal table. Installed the reviewed
schema, verified both control tables empty and all four immutability triggers,
then installed/read back the single stable registry. D1 reports primary APAC/SIN.
Deployed the unchanged reviewed Worker and then installed only role-token
SHA-256 hashes as a Worker secret. Four distinct raw role tokens plus a separate
stable journal encryption key were generated and saved using current-user DPAPI
in an owner-only directory outside Git; no raw key went to chat or the Worker.
Protected retries reuse existing keys; corruption stops setup without replacement.

The live endpoint is https://hisaab-control.jamalarain186.workers.dev. All four
roles passed authenticated identity inspection. Initialized/read back the
authenticated encrypted journal marker, currently zero revocations. A disposable
encrypted reference passed exact-byte/decryption readback; duplicate creation,
stale deletion, monitor writing, edge reference access and wrong-registry reads
were rejected. The exact test reference was removed and verified absent.
No real owner revocation or financial object was created.

The provider dashboard's initial 22 synthetic requests reported CPU P50 1.22 ms,
P90 2.122 ms and P99/P999 2.76 ms, zero runtime errors/CPU-limit exceedances,
wall time P50 102 ms/P99 311 ms, and memory P99 2,024,092 bytes. This is a small
initial sample, not 10/50-user capacity proof, hosted quota/outage testing,
scheduled recovery or an achieved RPO. [Non-secret observations](../feasibility/cloudflare-control-live-2026-12-03.json).

## Real disposable B2 version test and archive integration

The first live upload test stopped during upload-URL validation before its upload
HTTP request: official B2 upload URLs may contain a bucket/session path suffix.
The validator now accepts that documented bounded v4 suffix only on approved
HTTPS provider hosts, verifies the exact bucket component and rejects extra
paths, dot segments, foreign hosts/ports and redirects. No certificate or scope
check was disabled. The initial pending non-secret intent remains preserved.

A subsequent explicit disposable probe generated its own random opaque name
and AES-GCM key/content, with a durable intent saved before uploads. It uploaded
two 142-byte ciphertext versions, added one hide marker, downloaded both exact
file IDs after hiding, checked checksums and authenticated decryption, deleted
all three exact versions and re-listed to verify absence. A subsequent full
owners/snapshots inventory found zero upload/hide/unfinished versions. No financial
data or production healthy head was written. This verifies live API behavior,
not provider physical-copy erasure or 30-day lifecycle/retention.
[Non-secret version evidence](../feasibility/b2-version-probe-2026-12-03.json).

The combined B2/D1 archive transport now connects the operations worker through
explicit driver selection. Immutable financial bytes use exact B2 versions;
authenticated encrypted references and atomic head/restore generation use D1.
Time-indexed reference keys allow expired metadata cleanup even after provider
lifecycle erased the files, without downloading every active reference.
Unchanged owners use exact-ID metadata checks rather than financial downloads.
The existing S3 unversioned check still runs for every other transport; the B2
transport has no unversioned facade. Nine combined source groups cover full and
changed-owner verification, competing publication, retention/orphans, interrupted
deletion, missing/corrupt settings, provider-erased references and operator epochs.
Production capture, scheduled execution, independent monitoring and hosted restore
acceptance remain pending. The complete Windows operations suite passes 82 groups.

The timed-reference Worker update at source checkpoint 3ea2da0 was deployed as
version 3f15961e-afb0-48b7-b3fe-d75a4d69d869. The timed live reference probe passed
again at 10:24:44 UTC with the same journal/registry and zero revocations. The
control package's three runtime/privacy/Windows DPAPI groups, frozen-lock Edge
typecheck and four actual Deno HTTP groups also pass. The preceding independent
control checkpoint 7d48a69 passed complete CI run 47083264662. Canonical Supabase
source is still not deployed; all app readiness flags remain false.

## Private scheduled-job preparation

The existing Vercel Hobby account is now verified through its displayed owner
Gmail, GitHub username and authenticated CLI identity. It is the owner's account,
with other unrelated projects; those resources are not modified and their usage
shares the Hobby quota. No new signup or CLI access grant was needed.

The dedicated job source now uses a private new-Schedules function every 15
minutes, configuration disabled by default, strict project/database/role binding,
three serial attempts with linked 55-second cancellation and 30/60-second waits,
and fixed redacted diagnostics. Five focused tests and the source bundle pass.
An eleventh real local PostgreSQL contract proves abort closes an active query
promptly and rolls back its open transaction. This is preparation, not a deployed
or running recovery schedule. Protected live DB configuration, canonical migration
inventory/recovery-copy/rollback, runtime measurements and monitored execution
remain required.

## Inactive Vercel preview and current database inventory

Created only the dedicated Hisaab recovery project in the now owner-verified
Hobby account, with Node 24 and the reviewed monorepo root. The ready Preview
deployment has private source/logs, Vercel Authentication protection, a private
function output, no public route and one verified inactive 15-minute static
schedule. CLI environment selection requires both its deploying user and Git
branch; querying production or only the user selected no such environment.
No production promotion, enabled capture, runtime DB credential or healthy
financial head is configured. [Preview observations](../feasibility/vercel-recovery-preview-2026-12-03.json).

An earlier first deployment failed before build because directory negations in
the upload allowlist excluded its root. The corrected dry-run contains only
23 reviewed source paths/directories (147,366 bytes), and the explicit Preview
deployment succeeds. The CLI-generated local OIDC environment file was removed;
no credential or application financial data was uploaded.

The current Supabase connector lacks permission to Hisaab, so the existing
owner-signed-in dashboard supplied read-only inventory instead. It confirms the
same three applied migrations, 13 application tables with RLS, exact aggregate
financial rows zero, two Auth users and zero sessions. Canonical spaces are
absent. No schema, grants, user data, password or session was changed.
[Inventory observations](../feasibility/hosted-database-inventory-2026-12-03.json).
The owner has the existing database password. The reviewed local operator helper
will verify TLS/read-only inventory and protect it using DPAPI outside Git.
It never deploys a migration or installs that operator credential into runtime.

The complete local operations suite now passes 83 groups, including the new
database-input privacy check. The job's five groups, control's three groups and
eleven real PostgreSQL contracts pass. Checkpoint ea003e1 passed all jobs in
CI run 47088483730, including Android verification; later helper/evidence commits
require their own CI completion. There is still no signed device upgrade/release.

## Database preflight TLS correction

The owner's operator attempt stopped before credential persistence. Its old
generic diagnostic did not distinguish authentication from TLS. A same-machine
credential-free PostgreSQL SSL handshake reproduced SELF_SIGNED_CERT_IN_CHAIN:
the client lacked the provider's trust anchor, so password validity was not
established. No password reset, migration, data or runtime change occurred.

Downloaded the public Supabase Root 2021 CA from the exact link in the
owner-signed-in project's SSL settings, verified/pinned its fingerprint,
CA/self-signature and validity, and supplied it only to PostgreSQL clients.
Certificate-chain and hostname verification remain enabled. A real TLS 1.3
handshake now succeeds on the correct pooler hostname; a wrong hostname still
fails. No password was sent by either TLS probe. URL parameters cannot replace
the pinned trust options or redirect authentication. The job bundle packages
and tests the same public CA. The helper now records only allowlisted failure
categories, distinguishing TLS, authentication, network and inventory failures.

The complete local operations suite passes 86 groups and the job passes six,
including bundled certificate loading. The earlier helper checkpoint 337a6d5
passed complete CI run 47090588589; this correction requires its follow-up CI.
The owner must rerun the masked local prompt because the failed attempt did not
save its password. [Non-secret TLS evidence](../feasibility/database-tls-preflight-2026-12-03.json).

## Verified database operator and migration preimage

The owner's masked retry passed verified TLS/read-only inventory and saved its
operator password in current-user DPAPI outside Git. The canonical runtime still
has no database credential. A same-snapshot native PostgreSQL dump of hisaab,
public, auth and migration history was encrypted before writing to the owner-only
Operations directory. Official PostgreSQL 17.12 tools passed the vendor archive
SHA-256 and EnterpriseDB executable signatures.

Authenticated encrypted readback and an isolated local PostgreSQL restore passed:
all table counts/content digests and Hisaab schema/client grants match, including
the two Auth identities and zero sessions. Both pending migrations then applied
locally, denied direct client financial access and rolled back to the exact
preimage. Initial local rehearsal setup mismatches (default public schema and
operator-machine time zone) were corrected; no hosted writes were involved.
Automatic review rejected deletion of two stopped failed rehearsal folders;
these remain protected locally, with cleanup/retention tracked as outstanding.

The explicit empty-pilot rollout helper binds the verified preimage/rehearsal,
exact migration source hashes and current inventory. It commits the reviewed
pair and migration-history entries atomically, checks final RLS/client/server
grants and unchanged Auth data, and reconciles lost acknowledgements without
replaying DDL. Four new real-PostgreSQL groups and all 90 operations groups pass.
The prior TLS source checkpoint 72f5f0d passed complete CI run 47093497443.

At this source checkpoint the hosted schema is still the original three
migrations. The CLI's existing authenticated account now separately verifies
access to the correct Hisaab project; its function inventory is empty. Its
security advisor reports one warning, disabled leaked-password protection,
which requires a paid plan; no upgrade was enabled. Email OTP/Google are the
selected app identity paths. The connector's earlier access problem is not used
as permission to touch another project.

This local preimage is not independent disaster-recovery escrow or a hosted
restore acceptance result. Platform Auth settings, API keys and encryption roots
are outside the dump; local-copy expiry and interrupted-cluster cleanup remain
open. [Evidence](../feasibility/database-checkpoint-2026-12-03.json) and
[operator/rollback boundary](database-rollout-runbook.md).

## Hosted canonical schema and Edge deployed

The verified preimage authorized atomic application of canonical_command_sync
and independent_deletion_journal at 2026-12-03T11:44:38Z. Migration history now has
five entries and all 15 Hisaab tables have RLS/forced RLS. All client financial
table/column privileges and legacy bypass RPCs are denied; the reviewed server
RPCs remain service-only. The deployment checked unchanged Auth records and zero
financial rows before commit. A subsequent TLS/read-only operator verification
recognizes the exact five-entry history.

The official CLI's existing authenticated account configured exactly six Edge
journal settings from private child-environment references. Stored secret digests
match; no plaintext secret file, command argument, database operator password or
archive/operator control-role token was sent. finance-sync version 1 is ACTIVE
with platform JWT verification enabled. Anonymous and invalid-JWT POST requests
both return 401. Valid-owner financial/journal behavior still needs a real
authenticated owner session and native acceptance.

The post-deployment advisor has the existing paid-feature leaked-password warning
and informational no-policy notices for the two server-only canonical tables.
No client policy was added to suppress those intentional deny-by-default notices.
No billing or upgrade was enabled. Frozen-lock Edge types and four actual Deno
HTTP contracts pass; checkpoint 7862c3a passed complete CI run 47098117839.

App readiness flags, scheduled production capture and runtime database credentials
remain unconfigured/disabled. Independent key escrow, current-revocation hosted
restore, independent alerts, all-copy retention and device/pilot gates remain.
Four failed rehearsal directories are protected locally; automatic review rejected
the attempted removal of two of them. The earlier references to two folders
describe that rejected action, not a completed inventory/cleanup result.
[Hosted evidence](../feasibility/hosted-canonical-deployment-2026-12-03.json).

## Worker access and owner escrow preparation

The CLI-generated 20261203114728_archive_worker_access migration remains
**unapplied**. It creates a separate NOLOGIN/NOBYPASSRLS/NOINHERIT principal,
two-connection limit, three explicit recovery-table SELECT policies and only
the narrow journal-finalization RPC grants. Real PostgreSQL verifies rollback
of role creation, exact int64 reads through forced RLS, client isolation and
denial of financial updates, Auth/session reads and schema deletion. The job's
six groups now reject operator/postgres credentials and foreign database/ports.
No runtime login/password has been provisioned.

The owner selected an independent password-manager secure note. The local
helper has prepared a separate stable archive encryption key under current-user
DPAPI and validates the existing journal/operator/checkpoint recovery material.
Interactive owner reveal plus masked readback are required to create its
non-secret escrow receipt; piped/redirected reveal is blocked before decryption.
A Windows DPAPI test proves retry/corruption preservation and redirected-reveal
denial. Independent account save/readback is still pending; this step has not
enabled production capture or claimed a physical disaster recovery test.

The deployed backend checkpoint 103842f passed full CI run 47099773572. This
subsequent access/escrow preparation needs its own CI. Platform Auth settings,
identity mappings, hosted deletion/recovery drills, independent five-minute
monitoring, local-copy/provider retention and measured free capacity remain gates.

## Archive role deployed without a login

The five-entry canonical state received its own authenticated encrypted preimage
at 2026-12-03T12:02:01Z. Local restore matches all table digests and definitions,
and the exact archive role/grants migration passes verification plus transactional
rollback. The rehearsal now uses the verified vendor pg_ctl for orderly shutdown:
the embedded package's Windows force-kill leaves a stale postmaster.pid, which
the cleanup guard correctly refused. New successful rehearsals confirm shutdown
and remove only their new temporary cluster; six earlier failed private clusters
remain. The prior cleanup rejection has not been bypassed.

At 12:07:42Z archive_worker_access committed atomically with unchanged identities
and zero financial data. The hosted history has six entries. Live verification
proves NOLOGIN/NOBYPASSRLS, two connections, no API-role membership, no Auth reads
or direct financial writes, exactly the three recovery table SELECT grants, and
only the narrow finalizer access. Subsequent read-only verification recognizes
all six migrations. The security advisor now has only its original paid-feature
password warning; the canonical tables' explicit worker policies preserve client
denial. finance-sync remains ACTIVE with JWT verification on.

No worker login/password, Vercel runtime credential, active capture, app readiness
or billing setting changed. Owner note save was reported, but hidden readback
had not produced its receipt at this checkpoint. VerifyReceipt binds that future
receipt to the stable current recovery keys. The source worker/escrow checkpoint
dcdbc1f passed complete CI run 47101092396; the staged rollout extension requires
its own CI. [Preimage and hosted role proof](../feasibility/hosted-archive-role-2026-12-03.json).

## Restricted private Preview refreshed

The recovery-only deployment at source 60ba42d is READY Preview
dpl_FbXJDAuaNacCXQrkdoPoH1jGRouX, with Vercel Authentication protection. Its reviewed
dry-run has 24 entries/149,254 bytes and excludes operator setup/probe/compiler
scripts, local keys, application data, migrations and dependencies. The real
schedule listing still has exactly one inactive 15-minute private-function
schedule. The built validator requires the dedicated archive principal and exact
Hisaab host/database/port; it refuses postgres/operator credentials. No runtime
credential, capture invocation, production promotion or financial archive head
was created. [Observed preview](../feasibility/vercel-recovery-preview-restricted-2026-12-03.json).
