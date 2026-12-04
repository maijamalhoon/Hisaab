# Private scheduled capture

The dedicated Hisaab recovery project and a protected Preview deployment are
provisioned in the owner-verified Hobby account; its one private schedule is
verified inactive. No production capture or database credential is provisioned.
Existing projects share its quotas and must be
included in the capacity budget. No card, billing upgrade or paid trial.

The configuration uses new Vercel Schedules, not legacy Hobby daily Cron:
one private schedule/v1beta function every 15 minutes. Hobby has a 15-minute
jitter window and 5,000 shared runs per billing period, including manual runs.
Function failures have no provider retry. The handler allows three serial
attempts of at most 55 seconds with 30/60-second waits and a 275-second overall
signal, under the 300-second platform limit. PostgreSQL closes on cancellation,
interrupting queries and rolling back an active transaction. An aborted/late
result cannot be reported healthy. Atomic control publication handles duplicates
and concurrent invocations; no financial command is replayed.

Run npm ci --ignore-scripts then npm test here. The pretest builds only the
reviewed relative operations/shared source into dist; package dependencies remain
external and pinned. The SDK rejects ordinary requests before the callback.
Eight focused groups cover configuration/project/role/driver/database boundaries,
retry/redaction, warning handling, cancellation, the real schedule SDK and the
complete source dependency graph through the actual shipping filter.
The backend contract suite separately verifies active-query cancellation and
rollback against real isolated PostgreSQL.

Production capture is disabled unless HISAAB_CAPTURE_ENABLED is exactly true
and all protected configuration validates. Configure the explicit B2/D1/journal
drivers from the operations runbook, the independently preserved archive/journal
keys and scoped writer/archive-role tokens. For owner-managed setup, store only
`HISAAB_ARCHIVE_DATABASE_PASSWORD` as a provider Secret: the runtime constructs
the exact restricted pooler URL in memory and percent-encodes the password.
The legacy `HISAAB_OPERATIONS_DB_URL` route remains supported separately; defining
both is rejected. Neither route reads local protected operator credentials. Only the
exact project database or project-bound Supabase pooler is accepted; certificate
verification cannot be weakened through sslmode. No secrets belong in source,
command arguments or logs. No production healthy head is written during setup.

The validator now also requires the dedicated `hisaab_archive_worker` principal,
database `postgres`, and port 5432. Operator/postgres credentials are rejected.
The reviewed access migration creates a NOLOGIN/NOBYPASSRLS role with SELECT
policies only on the three recovery tables and the narrow deletion-finalizer
EXECUTE grants. It does not create a password or grant client-role membership.
The role migration is now deployed with its verified encrypted preimage and
rollback rehearsal. Its login credential remains pending; source tests do not
prove a live runtime connection. The restricted private Preview is READY with
one inactive schedule. No capture callback or production promotion has occurred.

Before deployment, verify the built function has its private schedule trigger
and the project root is recovery/job, with source files outside that root
included for the reviewed build. Preview schedules start inactive; do not enable
or promote to Production until migration inventory/recovery copy/rollback,
canonical deployment, current independent journal continuity and protected
configuration are verified. Never make the capture function a public fallback.
The build itself checks every bundled source against the root `.vercelignore`
and checks package/build inputs and the pinned CA. The shared health-only crypto
module is included explicitly; control Worker/operator/secret helpers stay out.
A negative build test removes that module and must fail, preventing a checkout
containing extra files from hiding an incomplete provider upload.
After deployment, prove scheduled execution/readback, duplicate/lost-ack behavior,
CPU/memory/runtime and shared quota use. The independent five-minute monitor,
weekly full verify, before-restore full verification, current revocation union,
physical-copy retention and one-hour RPO remain separate acceptance gates.

Primary documentation: [private functions](https://vercel.com/docs/schedules/quickstart),
[handling failures](https://vercel.com/docs/schedules/handle-runs),
[Hobby limits](https://vercel.com/docs/schedules/limits).

## Provider-managed credential checkpoint — 2026-12-04

The owner enabled only `hisaab_archive_worker` login and set its password through
Supabase's own Roles UI. Live readback confirms connection limit 2, no inherited,
role/database-creation, replication, superuser or RLS-bypass powers; Auth reads,
financial writes and financial commits remain denied. Its expiry is
2027-03-04T06:49:01.338374Z. This confirms configuration, not an authenticated
runtime connection. The blocked Windows credential bridge stays absent and is
not used by this provider-managed route. No runtime secret, schedule activation
or financial backup is implied by resetting the role password.

The new password field accepts at least 16 characters, bounds UTF-8 bytes and
rejects control characters/invalid Unicode. It supports password-manager URL
metacharacters through the actual pg parser without changing the fixed host,
role, database, port or pinned certificate validation. It must be a Secret on
the isolated recovery project, never the landing project or a public environment.

## Stage existing scoped backup settings

`stage-capture.ps1 -B2ReceiptFile <existing protected writer receipt> -ValidateOnly`
checks owner-only ACLs, the owner escrow receipt, current scoped writer identity
and the selected archive-role/key payload with no provider contact. It neither
reads nor provisions any database password. The real staging action omits
`-ValidateOnly`: it authenticates the existing B2 bucket/D1 registry and current
revocation journal, verifies the pinned Vercel project/root/Node version and
requires the already owner-entered database password as Secret in Production
and Preview. Only the archive role is forwarded; Edge/monitor/operator tokens,
DB administrator password and checkpoint encryption key are excluded.

The official pinned Vercel CLI receives each value through private stdin. Five
backup keys become Secrets; public routing/config values remain Config. The
capture enable flag stays false. Unknown pre-existing secrets cannot be adopted
without the matching protected CreateNew intent. Fingerprints reconcile a lost
creation acknowledgement without overwriting or revealing provider Secrets.
Metadata readback is not proof the server authenticated or that encryption keys
match an existing archive; actual runtime capture/restore remains required.
The installer cannot deploy, activate a schedule or request billing. All staging
helpers are excluded from the recovery deployment's shipping boundary.

This scoped runtime staging is a separate operation from the blocked DB-credential
bridge: the DB credential was created directly by the owner in Supabase and
entered directly as a Vercel Secret. The blocked helper remains absent. Endpoint
protection is unchanged; any new detection stops staging for review.

### Provider readback compatibility

The pinned CLI reports Config metadata as `type=encrypted, visibility=config`;
its `env list` value is ciphertext. Staging checks public values through the
supported `env run` command and a strict public-name-only child. No .env file is
written. The provider excludes all six non-exportable Secrets from that command,
and the child never accesses Secret names. CLI flags stay before the child `--`
separator; `env run` does not accept `--json`. The intent survives this readback
step failing and resumes without secret rewrites.

Provider preflight dependencies are loaded only for actual staging. Input-only
validation can run on a fresh Windows checkout without pg/provider packages;
the separate fixture copies only the two operator modules to prove that boundary.

## First private hosted checkpoint — 2026-12-04

Source 0a180d5 passed all required jobs in CI run 47290476951. The private Preview
`dpl_Gjj7obAGpmRFk5dr4PwVwaX3nd1r` received a deployment-only capture enable
override; project settings remain disabled in Production and Preview. One manual
invocation of the inactive schedule succeeded in 10,952 ms (execution
`schx_22KRZQSCSEMYWKPCEAQ00GX2EX`). The restricted database login, authenticated
exact-version B2 readback, encrypted D1 publication and health report completed.
No financial owner spaces or receipts existed at capture.

`stage-capture.ps1 -B2ReceiptFile <existing protected writer receipt> -VerifyArchive`
independently reads and authenticates the complete published archive and current
independent journal. It uses the existing archive-scoped material, contacts no
database, writes no remote state, emits only operational counts/times and never
writes decrypted financial files. Verification does not allocate a restore epoch,
restore a database, refresh health or turn a stale checkpoint healthy.

The actual first full verification read the checkpoint at
2026-12-04T07:42:15.927Z and the current journal at 07:49:48.332Z. All referenced
objects authenticated; owners/receipts/current revocations were zero. This is
infrastructure evidence only. Scheduled delivery, measured CPU/traffic, clean
restore, nonzero financial recovery, monitor activation, retention and physical
acceptance remain separate gates.

## Isolated recovery rehearsal

The explicit `stage-capture.ps1 -RehearseRestore -B2ReceiptFile <writer receipt>
-DatabaseArchiveFile <verified protected database checkpoint> -PostgresBin
<verified local PostgreSQL bin>` mode restores only into a newly created,
loopback-only temporary cluster. It cannot accept a hosted restore URL, read a
database operator password or provision a login. The separate checkpoint key and
operator control token are selected only for this mode; neither is sent to the
Vercel runtime. Normal staging and full verification still select archive scope.

The orchestrator authenticates the complete live archive and independent journal,
allocates a fresh monotonic D1 epoch with the operator role, and passes encrypted
temporary inputs to the existing isolated database rehearsal. That child restores
the separate identity/schema checkpoint, verifies its exact inventory/grants,
discards sessions and applies financial recovery only to an empty financial
target. Pre-existing revocations must be represented in the current union.
Readback compares exact projections, operation IDs/hashes/results, epoch and
revocations; it checks identity UUIDs and absence of sessions. No email-based
identity reassignment is permitted.

The temporary PostgreSQL data directory contains restored records under the
owner-only operations ACL; it is not an encrypted financial archive. Orderly
shutdown and scoped cluster removal must pass. Only newly created encrypted
handoff inputs are removed; earlier copies/clusters are never adopted for cleanup.
The result emits operational counts/booleans and leaves the live financial DB
untouched. A failed restore burns its allocated epoch instead of reusing it.

On 4 December the actual empty hosted 09:20:31.391Z checkpoint restored twice
with independent epochs 2 and 3. All comparisons/session/temporary-cluster checks
passed. Zero financial owners were present, so this does not close nonzero
recovery, platform identity restoration or all-copy retention acceptance. The
real PostgreSQL synthetic contract separately verifies 50 active restored owners,
revocation exclusion, exact readback and detection of a corrupted projection.
