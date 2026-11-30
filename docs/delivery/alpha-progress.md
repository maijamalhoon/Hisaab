# Working alpha: execution and progress

Updated 2026-12-01. User authorized implementation after confirming the complete approved product context. [Product scope](../product/scope.md) remains the full target. A checkpoint is not a reduced replacement scope.

## First usable checkpoint

Account → person → new loan → partial repayment → linked Home/account/person history → retained records after restart.

Implementation in app/ uses the pre-existing domain/schema scaffolding rather than starting over. The existing HTML prototype is unchanged. Local records use encrypted SQLite with random key material in platform-protected storage; the alpha has no connected cloud identity or synchronization yet.

| Work | Current state |
| --- | --- |
| Existing domain rules | Initial baseline: 11 tests passed, covering the existing financial and budget fixture groups |
| Native platforms | Android/iOS scaffolds generated; iOS build untested on Windows |
| Android toolchain | Verified NDK r28c installed; final Android debug APK builds successfully |
| Entry experience | Local-alpha welcome, selectable single currency, separate ephemeral fictional demo |
| Home / People / Money | Implemented and connected; Flutter light/dark references reviewed, small-screen/200% text checks pass; Redmi 6 review pending |
| Account / person creation | Forms, validation, private-person explanation, linked account history |
| Recording | Income/expense/transfer/new lending/borrowing/repayment; editable allocation and explicit reviewed excess splits |
| History and corrections | Account/person/activity views; reviewed linked reversal route |
| Privacy | Persisted hide-amounts setting, private chart masking; no app-PIN/biometric UI connected yet |
| Local correctness | 23 current desktop tests pass; analyzer clean; native Android 8.1/API-27 x86_64 encrypted loan/repayment/reopen scenario passes |
| Distribution | Personal test APK built at artifacts/Hisaab-Alpha-0.1.0-debug.apk; no public release/store publication |

The welcome and settings state that this alpha saves on the device and cloud sign-in/backup are not connected. Demo records use a separate memory database, never enter the personal vault, and disappear on exit. No pretend successful authentication, cloud backup or synchronization is shown.

The application does not use the pre-existing custom crypto vault_service.dart or incomplete sync scaffold in this checkpoint. Those require dedicated review/replacement/integration before their features can be enabled. An unused file is not a validated security feature.

## Current build and evidence

- [Install and test guide](alpha-testing.md).
- [Build evidence and source fingerprints](../feasibility/alpha-build-evidence.json).
- The APK is a universal development build including ARMv7, ARM64 and x86_64, approximately 222 MB. Its size/performance is not a production release measurement. It is development-signed under the separate .alpha application ID; production signing remains unconfigured.
- The continuation chat independently ran the native scenario on Android 8.1/API 27, confirming platform-protected storage round-trip, encrypted reopen, expected linked balances/outbox and wrong-key rejection. The previous owner also recorded an API-36 run. Neither is a physical Redmi 6/MIUI or hardware-backed biometric test.
- Two active chats were found sharing this checkout. The user selected the continuation chat; the original owner confirmed it stopped. Shared completed work and source changes are preserved. No further parallel edits/builds should be started in the original chat.
- The original Hisaab.html hash remains unchanged. Completed PostgreSQL and software-vault experiments were reused.
- Final APK verification: Android development signature verifies, installation succeeds on API 27, and the normal application's welcome screen renders. [Native screenshot](../assets/alpha-ui/android-api27-welcome.png). The debug launch initially exceeded Android's synchronous wait window before rendering; no startup benchmark is claimed. Physical Redmi 6 testing remains pending.

## Continue toward the complete agreed alpha

1. Finish this vertical flow, native build, screen review, restart and accessibility checks. Provide a clearly labelled personal alpha build and installation instructions.
2. Add the remaining local workflows: one-time bills, budgets/category settings/refunds, manual investment values, opening obligations, editing/archive/search, reminders, insights, export/restore and migration review. Preserve every agreed financial rule.
3. Complete identity, native app lock/key lifecycle, server validation/isolation, real multi-device synchronization, conflict UI and account recovery/deletion. Existing scaffold is reviewed evidence to build on, not a claim that these work.
4. Prove free-service OTP delivery/capacity, independent hourly recovery and deletion-safe restore; run the approved personal/task-based pilot. Expand direct installation only with the appropriate evidence.
5. Validate iOS on the required macOS/physical hardware before its later public release. Store publication is deferred.

Zero initial spending, up to 500 gradual pilot users, private records, future Android/iOS readiness and repository-only documentation remain unchanged. No external deployment, paid signup or store publishing is authorized by this checkpoint.

## Acceptance and reporting

Use [acceptance criteria](../product/acceptance.md) and the [feasibility evidence index](../feasibility/README.md). Record exact commands, test counts, device/build mode and limitations. Desktop success does not establish Redmi 6 performance, native key protection or disaster recovery.
