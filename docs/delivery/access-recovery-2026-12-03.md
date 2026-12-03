# Access recovery implementation — 2026-12-03

This is source work on the existing completion branch, not a deployed release.
The owner restarted Windows mid-task and requested continuation. All tracked
and untracked source changes survived; no clean/reset/reinstall was performed.

## Resulting behavior

Forgot PIN opens a separate recovery screen above the locked original routes.
A saved encrypted backup plus its recovery key can restore a separate physical
vault while preserving logical owner/vault identity and original operation IDs.
Online recovery is separately gated by email-ready and sync-ready: a newly
exchanged OTP and live owner UUID check authorize pulling accepted server
records only. A matching-looking email cannot recover another Auth UUID.

The new copy previews exact account balances, counts, owed/owing/net-worth
totals and retained-original limitations. It requires review acknowledgment and
a new four/six-digit PIN before publishing the protected selection. The original
database key, app-lock policy and unsynced intent are retained. Its saved copy
can be opened later through **Backup & export → Locked copies** with its own
original PIN/biometrics, for backup/export without sync or reminders.

The protected registry tracks active, sealed and staged physical copies. It
registers before allocation, serializes competing changes and verifies writes
by readback. Unknown publication results require reopening; failed recovery
never deletes either copy. Missing recovery files/keys/policies fail closed.
Verified account deletion discovers all registered copies for cleanup; ordinary
offline/expired-session errors never erase records. Backup restoration now also
disables budget alerts until explicitly re-enabled, matching reminder policy.

See [ADR 0004](../architecture/adr/0004-separate-recovery-vault.md) for proof,
publication, lifecycle, privacy and deletion boundaries.

## Verification scope

Windows: `flutter analyze --no-pub` clean and the complete **181-test** suite
passed with Flutter 3.50.1 / Dart 3.14.0. Command: `flutter test --no-pub
--concurrency=1`. This includes the existing financial, backup, sync, deletion,
responsive/large-text and lock regressions, plus 22 recovery cases. SDK engine
selection uses the existing pinned override described in the hosted-auth note;
no package upgrades were introduced.

Focused tests cover protected selection/corruption/concurrent publication,
separate fresh OTP/getUser checks, wrong owner, expired/consumed proof, accepted
projection and exact cursor/operation IDs, changed online heads, verified
deletion, incorrect backup key, ambiguous storage readback, cancellation,
200% text and nested-dialog lock privacy. A real encrypted SQLite file test
closes/reopens both recovery and original files using independently retained
keys; platform key storage is a test double in that case.

The Edge pull now returns the server-verified `ownerId`. Frozen-lock Deno
typecheck and four localhost actual-handler HTTP groups passed, including an
assertion that accepted projection responses bind that owner. The financial
engine, migrations and grant model were not changed. These use synthetic local
identity adapters, not deployed JWT/current-journal evidence.

During verification the background widget test exposed a test-cleanup wait
between a real async database close and Flutter's fake clock. Cleanup now uses
`runAsync`; inactive/resume still occurs during recovery, and the test asserts
that the private preview is hidden and publication remains blocked. Missed taps
are fatal in recovery widget tests; scroll animations settle before tapping.

[Actual recovery review capture at 320px and 200% text](../assets/access-recovery/review-320-200.png)
was rendered from the widget flow and inspected. It is synthetic test data,
not a phone screenshot or performance measurement.

## Remaining gates

- Real numeric-code verification/resend/expiry/replay/autofill, Google consent,
  cancellation, native callback and linking checks. One Gmail Inbox delivery
  and OAuth routing are recorded in [hosted auth evidence](hosted-auth-2026-12-03.md).
- Deploy reviewed canonical migrations and owner-bound Edge pull only after
  recovery-copy, grants, journal and rollback prerequisites are satisfied.
- Native secure-storage publication, abrupt process/power interruption, fresh
  and original PIN/biometric access, selected-file loss, all-copy deletion and
  production-signed in-place upgrade on Android. Local disk tests do not prove
  hardware-backed keys, MIUI behavior or native crash durability.
- Explicit device-only/old-install → authenticated migration preview and
  acceptance; this recovery route deliberately preserves same-owner restore
  checks and does not perform cross-owner migration.
- Independent off-site recovery/retention/capacity, two-device scenarios and
  pilot/UI/UX/performance acceptance from the approved scope remain open.

No billing/card setup, merge, APK release, hosted migration or Edge deployment
was performed. `HISAAB_EMAIL_OTP_READY`, `HISAAB_GOOGLE_READY` and
`HISAAB_SYNC_READY` remain false in release configuration.
