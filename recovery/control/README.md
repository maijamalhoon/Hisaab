# Independent control service

Source prototype; not deployed or connected to the canonical Edge gate/backup
worker yet. The financial ledger stays in Supabase. This Worker/D1 database is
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

POST HTTPS `/v1/read`, `/v1/create`, `/v1/cas`, `/v1/list`, `/v1/remove`, using
`Authorization: Hisaab <role>:<256-bit lowercase hex token>`. No query-string
credentials, CORS access or public application credential is supported. Tokens
are generated/protected outside source. Worker configuration contains only the
distinct SHA-256 token hashes in secret `HISAAB_ROLE_HASHES` (JSON keyed by all
four roles). A digest comparison examines all 32 bytes. TLS protects bearer
credentials in transit; leaked credentials must be revoked/rotated.

| Role | Reads | Mutations |
| --- | --- | --- |
| edge | Journal identity and individual revocations | Create a revocation only |
| archive | Encrypted control/reference reads and bounded listings | Create/CAS head; create/remove references |
| monitor | Encrypted control/reference reads and bounded listings | None |
| operator | Encrypted control/reference reads and bounded listings | Create journal identity; create/CAS restore generation |

Values use canonical base64 transport, maximum 16 KiB decoded; clients supply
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

- Build the bounded Node/Deno client and connect the journal and B2 reference/CAS
  publication protocol. Keep unversioned S3 checks strict on the existing path.
- Provision only on Workers/D1 Free, without billing/card upgrade. No account,
  binding, credential or deployed endpoint is created by these files.
- Measure actual request CPU against the 10 ms Free limit, primary-read latency,
  database rows/storage/requests and outage/quota behavior. Synthetic timings
  are not Cloudflare measurements. No financial archive/compression work belongs
  in this Worker.
- Verify server-side authentication/session-to-owner checks before journal calls,
  immediate revocation, lost acknowledgements, journal-first deletion completion,
  rollback recovery, credential rotation and independently delivered monitoring.

Eleven tests use real local SQLite with a D1 interface adapter. They exercise SQL
constraints, conditional concurrency, primary access, indexed pagination,
scope/registry failures, immutability, body limits and outages. They do not prove
Cloudflare runtime compatibility, free CPU/capacity or a live recovery service.

Primary documentation: [D1 prepared statements](https://developers.cloudflare.com/d1/worker-api/prepared-statements/),
[atomic batches](https://developers.cloudflare.com/d1/worker-api/d1-database/),
[primary reads](https://developers.cloudflare.com/d1/best-practices/read-replication/),
[Workers limits](https://developers.cloudflare.com/workers/platform/limits/).
