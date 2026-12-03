# ADR 0007: Bounded deltas and private versioned photo transport

Status: accepted implementation; hosted and physical acceptance tracked separately.

## Authority and compatibility

The complete version-1 canonical projection and operation receipts remain the
financial authority in Supabase. Money stays int64 decimal strings. The shared
Dart interpreter still determines every transition. Legacy pulls, portable
exports and independent recovery archives retain complete inline PNG photos.

Normal server computation receives a projection with existing photo bytes
masked, rather than repeatedly downloading all images. The service-only commit
locks the owner space and restores untouched photo fields from that exact
canonical base before calling the existing atomic receipt/CAS command function.
Explicit person-photo removal and profile commands retain the interpreter's
semantics, including an omitted profile photo clearing it. No client projection
or new financial posting engine is introduced.

## Derived wire representation

A trigger derives a photo-reference projection and opaque content tag on each
canonical state change. Photo versions are SHA-256 identifiers; their bytes are
served only from the authenticated owner's current canonical state, through the
same live-session and independent journal gates. These are separate API/cache
assets, with no public URL or external image bucket. Photos shared within one
owner's profile/people copy are fetched once per version. Removing the last
reference makes that version unavailable to subsequent asset reads.

A second trigger stores derived owner/epoch/cursor patches. Patches carry exact
changed rows, removed IDs, exceptional ordering and root metadata, plus bound
base/head tags. Ordinary appends do not retransmit the full history or its ID
list. Retention is bounded to 128 rows and 2 MB per owner; only the last 24 hours
are eligible for replay. Pruning runs on subsequent commits, and owner deletion
cascades immediately. The response is at most 1 MB of patches and must be
smaller than the full derived projection. Missing/expired history, large changes
and restored epochs fall back to full reconciliation. Unexplained same-cursor
tag changes or backward history require review before pending uploads.

The derived table is forced-RLS and has no client or archive grants. Eight
service-only public/private RPC signatures cover reads, masked computation,
commit and batches of at most eight private photo versions. All normal Edge
requests still verify the live user and journal; there is no revocation-absence
cache. A restore rebuilds derived state from complete authoritative snapshots;
derived columns and delta rows are excluded from financial archive payloads.

## Client publication and bounds

The encrypted SQLite cache holds the last accepted canonical wire base and
verified photo bytes, independently of the local projection containing pending
intent. Owner UUID, epoch, cursor, server tag and a local checksum bind the cache.
Network completion only stages it in memory. The same SQLite transaction that
installs canonical state and replays pending commands publishes that cache.
Failures, interruption and lost acknowledgements cannot advance it separately.
Migration and portable restore invalidate obsolete cache data.

The cache is limited to 12 MB and 2,048 photo versions; unused versions are
discarded when a new base commits. Each PNG remains within the existing 100,000
character and 128-pixel validation bounds. Wrong-owner responses, corrupt image
hashes, incomplete chains, unsupported versions and invalid orders preserve
the device copy. A missing photo version retries one full head, then fails
without replacing records. Deleted-owner status during image lookup clears the
same owner copy through the existing verified deletion path.

## Admission and rollout

Auth readiness does not enable financial authority. Edge sync defaults closed
unless HISAAB_SYNC_READY=true, HISAAB_SYNC_PILOT_LIMIT is explicitly 10 or 50,
and HISAAB_SYNC_OWNERS is a valid unique UUID list within that limit containing
the live owner. This is operator configuration, never a client request. Moving
from 10 testers to 50 requires the approved capacity/pilot evidence. Deletion
and existing revocation status remain available while admission is closed.
The app also keeps migration disabled while its separate sync flag is off;
viewing the original does not require enabling cloud writes.

Deploy only after a fresh encrypted seven-entry preimage, exact table/catalog/
grant/trigger inventory, isolated restore and rollback, required CI and service
access checks. The helper preserves older preimages without inventing trigger
evidence for them. Do not enable admission until independent recovery, current
health, free capacity and owner acceptance gates pass. Rollback/forward fixes
must retain journal and admission gates. No rollout enables billing or sync.

## Evidence and limits

Real PostgreSQL contracts check atomic photo preservation/removal, role/owner
isolation, exact deltas, epoch invalidation, bounded retention and 300 collection
transformations covering changed rows, removal, order and metadata. Flutter
checks cache publication/rollback, restart, tamper, missing versions, identity,
history review, deletion and lost acknowledgements. Deno HTTP checks exercise
the actual handler with synthetic Auth/PostgREST adapters.

[The local byte sample](../../feasibility/versioned-wire-results.json) uses one
owner and one 120px image repeated in profile/person fields. It is not a hosted
capacity or phone benchmark. Derived projection duplication and bounded delta
storage must be included in the pilot budget. Native performance, real provider
load, recovery, retention and measured 10-tester outcomes remain release gates.
