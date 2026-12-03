# ADR 0005: Address B2 archive versions explicitly

Status: immutable-object and explicit B2/D1 transport implemented; restricted
private-access and disposable exact-version readback/deletion verified live.
Production capture, scheduled recovery and full hosted acceptance pending.
Date: 2026-12-03.

## Decision

The approved no-card route uses Backblaze B2 for encrypted financial archives,
Cloudflare Workers/D1 for small independent control/revocation records, and an
isolated Vercel scheduled capture job. B2 access is configured; the scheduled
recovery service is not provisioned. Preserve the S3
adapter's rejection of enabled, suspended and unsupported versioning. B2 is
versioned storage and cannot be disguised as an unversioned S3 destination.

`B2ArchiveVersions` uses Native API v4. It returns a frozen reference containing
account, bucket, opaque name, exact file ID, byte count, SHA-1 transport checksum
and SHA-256 digest only after downloading that exact ID and checking them.
Consumers must still authenticate the AES-GCM archive and project/capture/owner
bindings. References belong inside authenticated encrypted control records,
never in a client-writable index.

The primitive deliberately exposes no `put`, latest-by-name read, conditional
write or `assertUnversioned` facade. An upload ID is not compare-and-swap. The
control integration needs primary D1 reads and atomic conditional SQL publication,
including revocations and restore generations. An ambiguous control-write
acknowledgement must not cause deletion of an upload that may be selected.
Retention must inventory unpublished/orphan versions too.

The explicit combined transport now wires existing full/changed-owner publishers
to encrypted D1 references and conditional control head/generation. References
bind project, object name, account, bucket, exact file ID and hashes. Their keys
contain original capture time and a hash of the opaque object name, permitting
bounded expired-reference cleanup after provider lifecycle already removed bytes.
Only this concrete version-aware transport selects that storage policy; every
other publisher transport still executes its original unversioned check.
No S3 check, journal absence protection or role boundary is bypassed.

## Provider and deletion boundaries

- Authorization must match the configured account, exactly one bucket and exact
  project prefix, with narrow role capabilities. Reader credentials cannot
  include write/delete rights. Broad/master keys and bucket configuration or
  retention-bypass capabilities fail closed.
- Inspection must show private access, readable disabled Object Lock, no default
  retention and no replication configuration. Missing/filtered settings fail.
  Actual response compatibility still needs hosted verification; do not loosen
  checks to make unknown settings pass.
  Live B2 returned an explicitly readable replication envelope with `value:null`.
  This means no configuration, matching the provider SDK's empty-value model;
  an unreadable flag or missing/unknown value still fails. The implementation
  requires the readable flag to be exactly true for that envelope, rather than
  adopting the SDK's permissive missing-field defaults.
- Provider-issued URLs must use HTTPS on recognized Backblaze hosts without URL
  credentials or unexpected ports/paths. Requests reject redirects, bound body
  and metadata sizes, use timeouts/cancellation and suppress provider error text.
  Mutations are not blindly retried after lost acknowledgements.
- Names are limited to the opaque `owners/` and `snapshots/` capture-time/UUID
  layout. Upload cannot reuse a capture time more than an hour behind the clock.
  Control records cannot be written or deleted through this primitive.
- Inventory includes every upload, hide marker and unfinished large-file version.
  Both pagination cursors are preserved. Loops, duplicate IDs, unknown actions,
  foreign paths and unbounded listings fail.
- Expired-name deletion inventories fully before mutation, deletes exact ID/name
  pairs, then inventories again. Name-level 404, hiding or successful delete
  acknowledgement cannot prove erasure. Remaining versions, quota, permission
  failure and outages fail. Partial deletion retries inventory what remains.

## Retention and readiness

The active target stays 29 days from original capture. Provider lifecycle settings
are reported without claiming readiness. B2 uses upload/hide ages and daily rule
processing: 29-day hiding plus one-day deletion does not establish a 30-day
ceiling. A reviewed earlier fallback must allow for both daily runs and upload
delay, then be verified on the actual account. Custom upload timestamps require
provider enablement and are not assumed. Retention while the job is stopped,
deleted-owner copies and all physical/provider copies remain hosted gates.

The initial primitive checkpoint created no resources. Subsequent owner setup
created the private B2 bucket and a restricted DPAPI-protected key, then verified
scope/privacy/lock/replication/lifecycle through the real adapter. See the
[source-bound read-only evidence](../../feasibility/b2-private-preflight-2026-12-03.json).
The dedicated Free D1 control service is now deployed and its initial CPU/role/
identity checks are recorded. A disposable encrypted B2 test uploaded two exact
versions, hid their name, authenticated both downloads and deleted all three
versions; subsequent full financial-prefix inventory was empty. Its earlier URL
validation failure stopped before upload, and the documented bucket/session
suffix is now accepted without relaxing host/TLS/scope validation. No Vercel
schedule, billing, public bucket or real financial archive was enabled.
Production capture, provider physical-copy retention and measured capacity remain
required. [Live version evidence](../../feasibility/b2-version-probe-2026-12-03.json).

## Evidence

Thirteen Node groups cover scope/privacy/configuration failures, credential
destination validation, a newer competing name version, tampered identity/bytes,
reader isolation, paired-cursor inventory, hidden/unfinished copies, verified
deletion, lost acknowledgements, quota/outage failures and response/cancellation
bounds. These use synthetic HTTP; the separate live preflight covers only
configuration/authentication. Required CI stays pinned to Node 24.21.0.

Primary documentation checked:
[authorize](https://www.backblaze.com/apidocs/b2-authorize-account),
[bucket inspection](https://www.backblaze.com/apidocs/b2-list-buckets),
[upload](https://www.backblaze.com/apidocs/b2-upload-file),
[exact-ID download](https://www.backblaze.com/apidocs/b2-download-file-by-id),
[version inventory](https://www.backblaze.com/apidocs/b2-list-file-versions),
[version deletion](https://www.backblaze.com/apidocs/b2-delete-file-version),
[lifecycle timing](https://www.backblaze.com/docs/cloud-storage-lifecycle-rules),
[D1 primary reads](https://developers.cloudflare.com/d1/best-practices/read-replication/).

[Provider replication parsing](https://github.com/Backblaze/b2-sdk-python/blob/master/b2sdk/_internal/replication/setting.py)
corroborates the explicitly readable empty configuration observed on this account.
