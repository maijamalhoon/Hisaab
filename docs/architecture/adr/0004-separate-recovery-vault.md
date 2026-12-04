# ADR 0004: Recover access into a separately protected local copy

Status: source implementation under verification; native/hosted acceptance open.
Date: 2026-12-03.

## Decision

Forgotten app PIN is not authorization to remove a database key, change the
original lock policy or discard pending financial intent. Keep the original
encrypted file and key. Prepare a new physical file/key/lock namespace with the
same logical vault and verified owner UUID. Review exact amounts and counts,
require an explicit choice and new PIN, then publish one read-back-verified
selection pointer in protected storage.

Register candidate identities before allocating files. The pointer lists active,
sealed and staged copies, so retries, interruptions and deletion can discover
them. In-process serialization rejects competing publication. This is not a
cross-process hardware CAS or native crash-durability guarantee; physical tests
remain required. Ambiguous publication blocks the old screen and asks to reopen
the protected selection. It never removes a candidate that may be selected.

## Proof and restore boundaries

- Online recovery uses a separate memory-only Supabase auth client and PKCE
  storage, `shouldCreateUser: false`, a new numeric OTP exchange, live `getUser`
  verification, and the exact existing Auth UUID. Email similarity cannot select
  or merge vaults. The live main account stays unchanged until final adoption.
- The fresh proof expires after five minutes measured with a monotonic clock,
  binds the original physical vault, is invalidated on leaving sensitive
  recovery steps, and is consumed once. Refreshing an old session does not mint
  proof. Recovery performs pull operations only; it never uploads original
  pending commands. The Edge pull binds the verified owner explicitly.
- Pull a complete accepted ledger, validate exact integer money, owner, cursor,
  epoch and linked records, then write only to an empty candidate. Immediately
  before publication, recheck the current server cursor/epoch and deletion gate.
  Changed records require a new review. A verified deletion enters the existing
  durable account-deletion path; wrong-owner deletion status cannot erase data.
- A valid authenticated portable backup and recovery key provide the alternate
  path, including device-only installations. Existing same-owner/same-logical-
  vault, digest, payload-hash, schema and relationship checks remain. Operation
  IDs survive, preserving server deduplication. Reminders and budget alerts
  remain off until explicitly enabled after restore.
- Physical identity differs from logical financial identity: existing original
  filenames/key names stay compatible. The selected recovery file must exist
  and have a valid lock policy; missing keys/files and corrupt pointers fail
  closed. Recovery never regenerates a key over a surviving database or WAL.

## Original intent, privacy and deletion

Old data remains accessible through Backup & export → Locked copies, using
that copy's original PIN/biometrics. This view starts neither sync nor reminders,
offers backup/export, and does not select the copy as current. Its nested
dialogs stay inside its lock boundary. Recovery never promises that freshly
verified email can decrypt unsynced original data.

Verified account deletion cleans all registered active/sealed/staged file and
database-key copies, plus the compatible original filename. Failed cleanup
keeps the deletion block for retry. Registry references remain discoverable;
recovery, cancellation and failed verification do not delete them. User-held
exports and disconnected devices retain the existing documented limitations.

## Rollout

Online recovery requires both email-ready and sync-ready gates. They remain
false until real auth, deployed owner-bound pull/current revocation checks and
native acceptance pass. This ADR does not deploy canonical migrations/Edge,
complete device-only-to-authenticated migration, or establish hosted disaster
recovery/retention guarantees.
