# Independent control service

The dedicated Worker/D1 service is deployed on the owner's verified Free account,
with the reviewed schema, stable registry and authenticated encrypted journal.
Live identity/role and disposable-reference checks passed. Initial metrics and
the remaining hosted gates are recorded in the
[delivery evidence](../../docs/delivery/hosted-recovery-2026-12-03.md).
The Node/Deno control client and explicit D1
journal driver and explicit B2/D1 archive-reference transport are wired in source;
production archive capture remains unfinished. The financial ledger stays in Supabase. This Worker/D1 database is
only for small encrypted revocations, journal identity, current archive pointer,
nonrepeating restore generation and opaque archive-version references. Clients
must authenticate/decrypt each envelope and verify its project/owner bindings.
Neither native apps nor browsers receive its service credentials.

`worker.mjs` has no Node imports, compression or financial archive crypto. It
uses prepared primary-D1 queries without the Sessions API. Live registry identity
is verified with reads/listing and guarded inside every mutation. Missing tables,
settings, identity mismatch, database failure and quota exhaustion fail closed.
A normal absent record is returned only under a live matching registry.

`schema.sql` requires explicit operator provisioning. A request never creates or
repairs a missing destination. Registry identity is immutable. Revocations and
journal identity have create-only API access and SQL immutability triggers.
Restore generations and the current head permit scoped atomic CAS. Only opaque
archive-reference records can be conditionally removed. A new random ETag on
each successful mutation prevents reusing an earlier revision token.

## Protocol and roles

POST HTTPS `/v1/inspect`, `/v1/read`, `/v1/create`, `/v1/cas`, `/v1/list`, `/v1/remove`, using
`Authorization: Hisaab <role>:<256-bit lowercase hex token>`. No query-string
credentials, CORS access or public application credential is supported. Tokens
are generated/protected outside source. Worker configuration contains only the
distinct SHA-256 token hashes in secret `HISAAB_ROLE_HASHES` (JSON keyed by all
four roles). A digest comparison examines all 32 bytes. TLS protects bearer
credentials in transit; leaked credentials must be revoked/rotated.

Every request also supplies `X-Hisaab-Recovery-Id` and `X-Hisaab-Registry-Id`.
The Worker rejects a mismatch after authentication and before any record lookup;
the client checks live identity through `inspect` too. A wrong destination cannot
silently report missing revocations. The shared client accepts only an exact
HTTPS Workers origin, rejects redirects and bounds responses/ciphertext/pages.
Unknown 404s, quota, corruption and network errors never become absence.

| Role | Reads | Mutations |
| --- | --- | --- |
| edge | Journal identity and individual revocations | Create a revocation only |
| archive | Encrypted control/reference reads and bounded listings | Create/CAS head; create/remove references |
| monitor | Encrypted control/reference reads and bounded listings | None |
| operator | Encrypted control/reference reads and bounded listings | Create journal identity; create/CAS restore generation |

Reference keys accept an optional 13-digit capture-time prefix before the
64-digit opaque hash. The combined transport always uses the timed form; legacy
untimed references remain available for disposable control probes.
Values use canonical base64 transport, maximum 16 KiB decoded, containing
authenticated encrypted bytes. Base64 alone is not encryption. Create accepts
`{key,value}` and returns a record or HTTP 412 for an existing key. CAS accepts
`{key,value,etag}`; only one concurrent matching revision can succeed. Removal
requires `{key,etag}` and is allowed only for references. Read accepts `{key}`;
only an explicit `{absent:true}` 404 is an absence result. Other errors fail.
Listing accepts `{prefix,after?}`, returns at most 100 keys and a continuation key,
and uses an indexed range in the same D1 batch transaction as registry readback.
No record ciphertext is included in listings. Every response uses `no-store`.

Stable configuration is `HISAAB_RECOVERY_ID`, `HISAAB_REGISTRY_ID` (independently
allocated UUID), `HISAAB_ROLE_HASHES` and binding `CONTROL_DB`. The same identities
must be explicitly installed in singleton `control_registry` after reviewing an
empty destination. Preserve them, the journal encryption key and every revoke
across provider changes. A new database must never silently replace an old
register. Operator database rollback/Time Travel can roll records back despite
API immutability; an incident requires current independent revocation union and
verified control/epoch continuity before reopening access.

## Remaining integration and hosted gates

- B2 reference/CAS archive publication is connected in source; live production
  capture is pending. Journal transport is selectable
  with `HISAAB_JOURNAL_DRIVER=d1`, `HISAAB_CONTROL_ENDPOINT`,
  `HISAAB_CONTROL_REGISTRY_ID`, `HISAAB_RECOVERY_ID`, and protected
  `HISAAB_JOURNAL_CONTROL_TOKEN`. Edge uses the `edge` role. Node backup/export
  defaults to `archive`; explicit provisioning uses
  `HISAAB_JOURNAL_CONTROL_ROLE=operator` with its separate token. Preserve
  `HISAAB_REVOCATION_KEY` across transport migration and carry every revoke.
  Unknown drivers fail; a failed D1 connection never falls back to S3. The legacy
  S3 path retains its GetBucketVersioning rejection, including through the new
  `assertSafeStorage` capability check. Do not run both old/new journals without
  a reviewed complete migration and verified current revocation union.
- Provision only on Workers/D1 Free, without billing/card upgrade. The committed
  Wrangler configuration binds the observed dedicated database UUID explicitly;
  it must not automatically create a substitute database. The independently
  allocated registry UUID in configuration and `initialize-registry.sql` is stable.
  No credential or deployed endpoint is created by these files.
- Measure actual request CPU against the 10 ms Free limit, primary-read latency,
  database rows/storage/requests and outage/quota behavior. Synthetic timings
  are not Cloudflare measurements. No financial archive/compression work belongs
  in this Worker.
- Verify server-side authentication/session-to-owner checks before journal calls,
  immediate revocation, lost acknowledgements, journal-first deletion completion,
  rollback recovery, credential rotation and independently delivered monitoring.

Eleven Worker groups and eight client/journal groups use real local SQLite with
a D1 interface adapter. They exercise SQL
constraints, conditional concurrency, primary access, indexed pagination,
scope/registry failures, immutability, body limits and outages. They do not prove
Cloudflare runtime compatibility, free CPU/capacity or a live recovery service.

## Deployment tooling and local runtime check

Run `npm ci --ignore-scripts`, `npm test`, and `npm run check` here. Wrangler is
pinned to 4.170.0 and its Miniflare runtime to 5.20261129.0-beta. The test uses
Wrangler's own exported V4-options converter, matching this Miniflare version.
It runs the actual Worker module in local `workerd` with a real local D1 binding,
including schema/triggers, missing registry, identity mismatch, role denial,
concurrent CAS, indexed listing and immutable revocations. It does not contact
or mutate the hosted database and uses disposable synthetic bytes/tokens only.
Dry-run verifies bundling and exact binding configuration without deployment.

Before remote schema execution, independently verify the account/database IDs
and that no user tables exist. Apply `schema.sql` once, verify zero control rows
and zero registry rows, then apply `initialize-registry.sql` once. An existing
or mismatched registry stops setup; never use replace/upsert or delete it.
Generate distinct production role tokens and the independent journal encryption
key outside Git, protect them in the owner's OS store, and install only role
hashes in Worker secret `HISAAB_ROLE_HASHES`. Do not send raw credentials in chat.
OAuth/credential consent is an owner step. Restrict deployment authorization to
Workers/D1; do not request billing, R2, Pages, zones, KV or unrelated products.

The Windows owner utility supports preparation, hash installation and live probe
actions. It uses the existing owner-only operations directory and CreateNew/
current-user DPAPI, never overwrites an existing bundle, and passes protected
data through a private stdin pipe. Only hashes reach the Wrangler secret installer.
The probe uses synthetic encrypted references and removes only the reference it
just created. Existing journal identity is authenticated rather than replaced.
Preserve the protected bundle independently before real users; this single-machine
DPAPI copy is not a disaster recovery key escrow. Never paste it into chat or Git.

Primary documentation: [D1 prepared statements](https://developers.cloudflare.com/d1/worker-api/prepared-statements/),
[atomic batches](https://developers.cloudflare.com/d1/worker-api/d1-database/),
[primary reads](https://developers.cloudflare.com/d1/best-practices/read-replication/),
[Workers limits](https://developers.cloudflare.com/workers/platform/limits/).
# Scoped Supabase Edge journal installation

`protected-control.ps1 -Action install-edge` uses the existing DPAPI-protected
keys and the already-authenticated official Supabase CLI 3.5.0. The committed
project config contains six `env(...)` references. Only the Edge role token and
the journal encryption key enter a private child environment; the archive,
monitor/operator roles and database operator credential are excluded. No secret
value enters command arguments or plaintext files. The helper verifies provider
secret digests against the intended values and preserves provider-managed keys.
Run the four control tests before this explicit operator action. Platform JWT
verification remains enabled for finance-sync. Its live unauthenticated checks
do not establish valid-owner journal/sync acceptance.
# Protected Edge updates

`pwsh -NoProfile -File recovery/control/protected-control.ps1 -Action deploy-edge`
reuses the existing DPAPI control envelope, verifies the six scoped journal
settings by provider digests, and deploys only finance-sync through the pinned
official CLI. Keys reach config `env(...)` references in a private child
environment, never arguments or plaintext files. The helper then requires the
correct project, ACTIVE function and JWT verification before reporting success.
It does not forward the database operator credential, prune other functions,
enable financial sync or activate scheduled recovery.

## Independent health monitor (disabled until acceptance)

See [ADR 0008](../../docs/architecture/adr/0008-independent-recovery-health.md).
The additive `health-schema.sql` creates two bounded singleton tables; review and
apply it explicitly to the existing D1 UUID, never replace the registry.
`protected-control.ps1 -Action install-health` reads the existing protected
archive parent locally, derives a health-only key and sends only that key over a
private CLI pipe. It does not activate Cron, send alerts or configure financial
runtime credentials. Never paste any parent/derived key in chat or arguments.

Authenticated `health-read`, `health-publish` and `health` endpoints use the
existing identity headers. Monitor may only read; archive/operator may publish;
Edge is denied. `health` requires a recent matching independent tick and a
successfully acknowledged alert route before `ready` can be true.

Activation requires owner escrow readback, actual capture/full verification and
an owner-observed alert route. For a webhook, install its URL and independent 256-bit
token as protected `HISAAB_HEALTH_ALERT_URL` / `HISAAB_HEALTH_ALERT_TOKEN`; never
reuse control/archive credentials. Then explicitly set
`HISAAB_HEALTH_MONITOR_ENABLED=true` and Cron `*/5 * * * *` in reviewed config.
Measure actual scheduled CPU against Free 10 ms, D1 operations and missed ticks;
test stopped capture at 45/60 minutes, stopped monitor, corrupt/missing head,
delivery failure/retry and recovery before admitting financial users. A provider
acknowledgement alone is not evidence the owner received the message.

Current source leaves the Cron list empty and enable flag false. Source/runtime
tests do not establish live monitor/alert, one-hour RPO or retention acceptance.

## Private Brevo SMTP alerts

The alternative `HISAAB_HEALTH_ALERT_PROVIDER=smtp` uses one protected JSON secret
`HISAAB_HEALTH_SMTP` with `user`, `key`, `from`, and `to`. Use a separate SMTP
send credential, not an API key with access to OTP email logs. The relay is pinned
to `smtp-relay.brevo.com:465` with implicit TLS; there is no plaintext/STARTTLS
fallback. Bounded replies and an eight-second timeout fail closed. Only the
actual health status and time are mailed; financial records are excluded.

The owner-only `prepare-health-smtp.ps1` captures the key into current-user DPAPI
outside Git and rejects redirected capture or silent replacement. Then
`protected-control.ps1 -Action install-health-smtp` stages only that route using
private Wrangler stdin. It cannot enable Cron or send a message. Credential or
recipient changes invalidate previous alert acknowledgement. A lost SMTP ACK
can cause a later retry to deliver a duplicate notification; the monitor lease
bounds concurrent attempts, and SMTP is not an exactly-once delivery service.

`protected-control.ps1 -Action test-health-alert` explicitly requests one real
status email via the operator-only endpoint. This test never writes scheduled
freshness or alert readiness. The response confirms relay acceptance only; the
owner must independently check the Inbox. `-Action check-health` reads current
status using the read-only monitor role. Free Worker CPU, real scheduled delivery,
warning/recovery and unavailable-provider tests remain required before activation.
Primary references: [Brevo SMTP](https://developers.brevo.com/docs/smtp-integration)
and [Workers TLS sockets](https://developers.cloudflare.com/workers/runtime-apis/tcp-sockets/).
