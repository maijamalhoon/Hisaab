# Security, privacy and recovery design

Status: approved protection outcomes; proposed mechanisms awaiting native/hosted/restore validation. [Product scope](../product/scope.md) owns the commitments. Do not describe desktop crypto checks as a production security audit.

## Threat and trust boundaries

Protect against cross-user access, stolen tokens, replay/duplicate posting, accidental disclosure, lost devices, interrupted writes, invalid imports, provider failure and incorrect restoration. Managed infrastructure may read plaintext for financial validation; privileged access is technically capable of decrypting it. Use least privilege, restricted operator access and audited maintenance. Do not advertise end-to-end encryption or zero knowledge.

Use TLS, encrypted local/server storage and independently encrypted off-site backups. Keep secrets outside source and logs. Names, notes, amounts, photos, raw operation payloads, PINs and tokens must not enter public diagnostics or examples.

## Authorization

Enable RLS on exposed records, check ownership on reads and WITH CHECK on inserts/updates where applicable, and use composite ownership constraints. Clients cannot supply trusted owner identity or obtain service-role keys. Financial tables are command-only for mutation.

Validate live account/vault status and relevant sessions/devices on every path, including sync, files, exports and privileged handlers. Revoking a refresh token alone does not instantly invalidate an already issued JWT; design explicit active-status/session checks rather than promising immediate revocation from token expiry behaviour.

Narrow privileged database functions need a fixed search path, minimal grants and complete invariant validation. Avoid broad SECURITY DEFINER helpers. Actual Supabase request-claim/session propagation must be tested separately from the local SQL-login experiment.

Avatar objects remain private. Avoid permanent/public URLs or long-lived bearer links that outlive revoked access. Validate MIME/content/size and safe processing, bound quotas and strip unnecessary photo metadata.

## Authentication and recovery

Managed email OTP with numeric token template, auto-submit once and expiry/resend/abuse controls; Google with supported native OAuth/PKCE and verified redirects. Account linking requires proof of existing identity; equal-looking email fields do not justify silently merging financial vaults. Preserve future iOS-compliant privacy-preserving sign-in.

Store session credentials in suitable platform protection, separately from the database key. Identity recovery re-verifies account control. Optional app lock is independent from server sign-in.

Supabase's default email sender is restricted to project-team addresses and low rate limits. The project's temporary Brevo custom SMTP now has one confirmed owner Gmail Inbox delivery using the numeric OTP template. Google provider configuration and PKCE routing are verified; successful native login and the remaining delivery/expiry/replay checks are pending. This is not production delivery assurance. [Hosted evidence](../delivery/hosted-auth-2026-12-03.md), [SMTP source](https://supabase.com/docs/guides/auth/auth-smtp), [passwordless email](https://supabase.com/docs/guides/auth/auth-email-passwordless).

## Local vault and app lock

Use a fresh random database key for each account/installation. Bind wrappers to account/vault/purpose/schema through authenticated metadata. A second device rebuilds from accepted server records using its own local key.

A four/six-digit PIN is low entropy and is not the database encryption key. Combine a calibrated PIN wrapper with platform-bound protection and persisted retry/backoff policy. Do not claim custom PIN attempts inherit OS hardware credential throttling.

Biometrics must authorize cryptographic key use or an access-controlled Keychain item. A successful prompt boolean followed by unrestricted key retrieval is insufficient. Check actual Keystore security level; never assume StrongBox or facial authentication support on Redmi 6.

Changing PIN rewraps a key after verification. Keep independent valid fallback/recovery routes, without leaving an unrestricted bypass when app lock is enabled. On lock/background release key access and close/seal the database according to explicit lifecycle. Sync while locked may need to defer.

Sign-out seals and quarantines the original account's unsynced vault; account switching cannot mount or upload it. Forgotten PIN can restore synced data after identity verification, but never-synced data requires a surviving local/recovery key. Preserve sealed data until explicit recovery/discard resolution instead of silently erasing it.

[ADR 0004](adr/0004-separate-recovery-vault.md) implements a separate physical recovery file/key/lock, protected active/sealed/staged registry, one-use fresh owner verification, accepted-only online pulls, backup-key recovery and original-copy backup/export access. Missing recovery files/keys/policies fail closed, and owner deletion retains discovery of all registered copies. Native crash/upgrade/biometric and hosted revocation acceptance remain required. Database key access is OS protected; the current optional app PIN gates the UI and does not encrypt or rewrap that database key.

The [security experiment report](../../experiments/security/README.md) owns detailed proposed wrapping, native access policy, biometric invalidation, portable backup and OS transfer findings. Its software model passed 23 checks; native security remains untested.

## Financial durability

Commit projections, operations and outbox atomically locally. Server validation, postings, receipt and change group commit together. Protect retry identity and ordered cursors. Test process termination, lost acknowledgment and schema migration boundaries. A successful SQL commit is not evidence that every mobile filesystem/power-loss case was tested.

Use verified encrypted SQLite and its appropriate cipher/integrity settings; verify wrong-key schema reads fail. Protect WAL and temporary/backup paths. PIN rewrap and actual database rekey are distinct interruption-sensitive operations. Keep the last verified key/file until replacement is committed.

Portable user backups need consistent snapshots including pending operations and version metadata. Encrypt independently with a high-entropy recovery secret or suitable strong passphrase, never merely the short app PIN. Preserve operation IDs on import and review duplicates before merge. Exclude inappropriate raw vault/session material from uncontrolled OS backup/device transfer.

## Disaster recovery

**Approved RPO target: at most one hour of latest synchronized data at risk after catastrophic server loss.** This is not a completed guarantee. Proposed RTO is service restoration within 24 hours; it has not been separately approved or measured.

Daily provider backups do not meet one-hour RPO. Database backups also do not automatically include avatar files, auth configuration, secrets or deployed functions. Keep an explicit recovery inventory.

Candidate: independent encrypted base snapshots plus incremental accepted changes, covering all necessary nonfinancial metadata, conflicts, receipts, budgets, identity mappings and file manifests. A half-hour export cadence could leave retry margin, but actual scheduler, independent private storage, capacity and restore procedure are unvalidated. Full hourly dumps can exceed free egress. Incremental replay is a proposal requiring proof, not a shortcut assumed correct.

Current source adds a changed-owner archive worker with conditional publication, compressed AES-GCM envelopes, authenticated remote readback and a 15-minute retrying cadence. Compact cursor/epoch/receipt-count metadata avoids repeated downloads for unchanged owners. New owner components and the complete encrypted manifest are authenticated before conditional publication; weekly refresh prevents expired dependencies. Legacy full archives remain readable. [ADR 0003](adr/0003-changed-owner-recovery.md) defines the source/retention/restore invariants. Its independent health command warns at 45 minutes and fails beyond 60; periodic full verification additionally detects missing/corrupt archive objects. A marker or reused-object HEAD check is not a restore drill; full verification authenticates every component. Retention uses original capture time with a 29-day sweep and requires a provider lifecycle fallback. Versioned/suspended buckets are rejected. This code has synthetic storage/real PostgreSQL tests; no off-site runtime/storage/alerting has been configured. Since compression occurs after the query, measure raw database egress as well as object upload/readback before approving pilot capacity.

Restore epochs come from an authenticated conditional registry outside database snapshots. Recovery must allocate a new generation even when retrying an old checkpoint after an interrupted restore; incrementing only the snapshot's epoch can repeat a generation already seen by devices. Restores require empty spaces/receipts, valid identity mappings, current independent revocations and a freshly allocated greater epoch. A separate encrypted immutable revocation journal now gates every canonical Edge request before SQL access. An authenticated project marker prevents wrong/missing storage or keys from looking like an empty register. Journal-first deletion/readback precedes SQL finalization; the periodic worker retries finalization independently of devices. Legacy client read/deletion RPCs and obsolete direct profile/register/actor grants are removed, including historical column-level profile updates, so they cannot bypass the gate. Restore exports the independently current journal and retains the same gate on the recovered deployment. Identity recovery and hosted journal/rollback acceptance remain open; periodic snapshot tombstones alone cannot cover every deletion since capture.

Measure the age of the **actual recoverable snapshot/checkpoint** inside a verified completed off-site copy. Job schedule/completion time alone is insufficient. Alert before the one-hour bound is breached; test retries and missing increments. GitHub scheduled jobs can delay/drop, and an owner's sleeping PC is not a dependable sole scheduler. No hourly guarantee is claimed from either.

RPO age is assessed at a verified incident time when restoring later; live health always uses the current clock, and current revocations never inherit the old incident reference. Incorrect/future incident times, expired components and genuine RPO misses fail closed. Recovery readiness is distinct from healthy operation.

A restore drill must rebuild an empty environment, decrypt/verify data, restore exact balances/history/relations/operation receipts/files, apply deletion/revocation protections, reset restore epoch and resynchronize clients safely before opening access.

See the [backend report's zero-budget findings](../../experiments/backend/README.md) and [pilot plan](../delivery/pilot-plan.md). No paid backup subscription or off-site destination has been provisioned.

## Deletion and retention

Immediately revoke service access before asynchronous purge. Remove service-held financial/profile data, files, conflicts, command payloads, relevant logs and backup versions within the approved maximum 30 days.

Keep a minimal deletion/revocation register outside old restorable snapshots; apply it before a restored service can serve old data. Define its privacy/retention policy and do not revive sessions from a backup. Verify provider retention actually permits the promise; provider-managed backup limitations cannot be ignored.

Connected devices clear financial/profile/photo/outbox/reminder copies when receiving a verified owner-bound deletion status, block writes and old backup restore, and persist a deleted-vault marker. Session expiry, offline errors and mismatched deletion responses do not erase records. Native cleanup failures retain the blocked state and retry cancellation. Offline devices and previous exports cannot be instantly recalled. User-controlled exports are outside service-held backup deletion.

## Required security evidence

Cross-user read/write/file/export adversarial checks; direct mutation denial; live revocation; JWT/device handling; OAuth linking; native lock/key lifecycle; wrong-key DB access; backup/transfer/reinstall behaviour; exact restore; deletion filtering and 30-day lifecycle verification.

Passing local database RLS and software-envelope checks only supports those specific mechanisms. None proves a hosted service, compromised-device resistance or third-party penetration review.

Sources: [Supabase sessions](https://supabase.com/docs/guides/auth/sessions), [Android Keystore](https://developer.android.com/privacy-and-security/keystore), [OWASP biometric key-use weakness](https://mas.owasp.org/MASWE/MASVS-AUTH/MASWE-0020/), [Android backup rules](https://developer.android.com/identity/data/autobackup), [PostgreSQL pg_dump](https://www.postgresql.org/docs/17/app-pgdump.html).

