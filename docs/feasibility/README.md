# Feasibility status and experiment evidence

See the [consolidated repository review](../delivery/repository-review-2026-12-01.md) for baseline defects and the Windows continuation. Earlier Linux audit evidence is preserved in [repository-review-evidence.json](repository-review-evidence.json); new Windows probes are recorded separately rather than overwriting it.

Updated 2026-12-02. Scope approval is separate from observed results. Repository-relative links remain authoritative across development machines; historical absolute toolchain paths describe their original evidence hosts.

## Current 0.2.0 source under review

See [current delivery evidence and limitations](../delivery/alpha-progress.md): 156 normal tests/clean analysis in CI, [10 native PostgreSQL groups](canonical-sync-results.json) and [4 actual Deno HTTP groups](edge-http-results.json). The server engine is generated from the same Dart financial interpreter. Hosted identity/provider/recovery, physical-device acceptance, native UX/accessibility/performance and pilot capacity remain open. Version-specific screen inventories and viewport evidence are recorded in the current progress. Results below remain version-specific historical evidence.

The [visual-first follow-up](visual-first-checkpoint.json) records the 52-state/six-viewport matrix and exact final source hashes. It is separate from the earlier production-signed artifact metadata.

Recovery operations now have twenty-seven Node tests for authenticated compressed archives, publish/readback failures, checkpoint health, conditional concurrency, retention and restore generations. The real S3 SDK talks to a synthetic local storage service; no external archive is provisioned. [Runbook and limitations](../../supabase/operations/README.md). PostgreSQL recovery evidence also records raw/compressed fixture size and denial/rollback controls; sparse synthetic records do not establish pilot capacity or hosted RPO.

The [independent deletion journal checkpoint](deletion-journal-checkpoint.json) records configuration identity, journal-first finalization/reconciliation, rollback denial and connected-device cleanup. Hosted journal/identity recovery and native lifecycle proof remain gated. [ADR 0002](../architecture/adr/0002-independent-revocations.md) records this boundary.

The [pilot volume assessment](pilot-capacity.md) and [aggregate measurements](pilot-capacity-results.json) quantify the full-snapshot egress limit at 50 synthetic owners. Changed-owner recovery now reduces the backup model substantially; larger changed-state/photo traffic and hosted acceptance remain engineering gates; this is not a hosted capacity pass.

The [changed-owner recovery checkpoint](changed-owner-recovery-checkpoint.json) records reuse, receipt-only changes, concurrent SQL snapshots, exact composed restoration, independent revocations, retention/repair and incident-time RPO controls. It does not establish hosted operation.

## Historical 0.1.3 source

The [account/reminder/backup checkpoint](account-reminders-backup-checkpoint.json) records 77 desktop tests, clean analysis, the Android test artifact and explicit native/provider/sync limitations. The protected Supabase foundation is separately covered by [13 PostgreSQL contract checks](core-contract-results.json) and live grant/RLS inspection recorded in [progress](../delivery/alpha-progress.md).

### Earlier 0.1.2 source

The [local-finance checkpoint](local-finance-checkpoint.json) records the latest Windows checks, connected bills/budgets/debts/valuation/correction flows, appearance controls and Android artifact status. It is separate from the historical builds below. See [current implementation progress](../delivery/alpha-progress.md); do not infer new native-runtime results from an earlier APK.

## Completed evidence

| Experiment | Observed result | Supports | Does not prove |
| --- | --- | --- | --- |
| [Native PostgreSQL](../../experiments/backend/README.md) | **11/11 passing**, PostgreSQL 17.12 Windows x64, Node v24.19.0 | Real concurrent transactions, RLS/grants, idempotency, exact integers, retained conflicts, rollback and ordered cursor; sequence-race negative control | Hosted Supabase/JWT/session/email, complete ledger, mobile sync, load or backups |
| [Vault envelope model](../../experiments/security/README.md) | **23/23 passing**, Node built-in crypto | Random-key envelopes, tamper/context rejection, independent routes, PIN replacement and synthetic backup/sealed-pending mechanics | Native Keystore/Keychain/biometrics, encrypted SQLite, power loss or mobile PIN resistance |
| Prototype audit | Earlier source snapshot fully reviewed | Source-defined screens/actions/calculations/source-colour contrast | Current native rendering or user-study results |
| [Flutter/Drift desktop persistence](../../experiments/mobile/README.md) | **9 tests passed** with four original report checks and eight integrity cases | Encrypted DB/WAL controls, exact large integer, atomic outbox, idempotency, bounds, migration/retry, encrypted backup, actual process termination before/after commit | Android/iOS encryption, physical power loss, native keys, complete financial rules, hosted sync or recovery |
| [Working alpha](../delivery/alpha-progress.md) | **23 desktop tests passed**; analyzer clean; final APK builds; native scenario independently passed on Android 8.1/API-27 x86_64, with API-36 evidence recorded by the original owner | Linked account/person/loan/receipt/history, restart persistence, rollback/idempotency, bounded writes, UI review/allocations/currency and 200% text; Android protected-storage round-trip/encrypted reopen/wrong-key denial | Physical Redmi 6 behaviour, hardware-backed key attestation/biometrics, iOS, cloud identity/sync or hourly disaster recovery |

Scripts, results, reports and lockfiles were copied byte-for-byte from isolated experiments. They were not rerun merely for documentation migration. Dependencies, runtime clusters and toolchain binaries were excluded.

## Historical experiment environment

Windows/PowerShell with Node, Git and Python. Android SDK at `C:\Users\jamal\AppData\Local\Android\Sdk`, with platforms/build tools/system image. Android Studio JBR 25.0.2 and verified NDK 28.2.13676358 now successfully build the Android alpha using Gradle 9.5.0. The earlier incomplete NDK block is resolved.

ADB originally showed no connected device. A configured API-36 x86_64 emulator subsequently booted and passed the native persistence scenario. The Play image imposes 2,560 MB guest RAM even when a smaller amount is requested; staging compilation and emulator execution reduced host memory pressure. User owns Redmi 6; its actual OS/ABI/memory/security/biometric capabilities remain unmeasured. No Mac/iOS device was inspected.

The continuation owner then installed Google's checksum-verified Android 8.1/API-27 default x86_64 image in a separate task-local AVD with 768 MB guest RAM. Its native integration test passed with the current domain/storage code. This provides an older Android compatibility check and does not replace physical phone validation. [Build/test evidence](alpha-build-evidence.json).

Docker CLI exists, daemon is not running and was not reconfigured. Native PostgreSQL used localhost and was stopped. No cloud resources or OS services were created.

Flutter stable checkout and verified Android command-line tools are in the ignored Hisaab-feasibility/tools folder. Versions: Flutter **3.50.1**, Dart **3.14.0**, DevTools **2.61.0**, framework revision `ae9b586f34`. The working Android alpha builds successfully. No paid service or cloud project was provisioned.

## 0.1.1 usability iteration

[Version-specific build evidence](alpha-0.1.1-build-evidence.json): 26 desktop tests, clean analysis and one visual-render scenario passed. The universal development APK builds and its manifest/signature verify. New checks cover the direct expense workflow, large-text/reduced-motion action and settings sheets, and persisted touch-feedback preference. The same application ID/certificate, unchanged database schema and encrypted reopen tests support compatibility, but a physical signed-upgrade test is still pending. Preserve the earlier 0.1.0 native results as historical evidence; they were not rerun for this APK.

The owner reported save/close/reopen success on Samsung S22 with 0.1.0 and found the UX too complicated. This feedback motivates refinement; it does not validate all persistence, security or performance requirements.

## Remaining evidence

| Area | Required next proof |
| --- | --- |
| Flutter toolchain | Android debug APK builds; production/profile signing, release performance and iOS build remain |
| Drift/native SQLite encryption | Desktop integrity subset and Android wrong-key/encrypted-reopen flow passed; native migrations/backup/key invalidation and iOS still need proof |
| Local outbox | Desktop transaction/retry/termination checks and Android linked loan/receipt/reopen passed; broader domain and physical power-loss scenarios remain |
| Redmi 6 | Real OS/ABI/key inventory, release performance, native lock/key lifecycle and signed upgrade retention |
| Full finance | Shared golden fixtures for all acceptance cases, multiple allocation/bills/refunds/budgets |
| Multi-device transport | Lost acknowledgment, reconnect/paging/snapshot/conflict review/lifecycle |
| Hosted authorization | Verified identity/session propagation, direct mutation denial, live access revocation and files |
| Free OTP | Real numeric delivery/expiry/resend/recovery, abuse and quota behaviour |
| Recovery | Independent encrypted restore, actual checkpoint-age monitor, exact records/files and deletion replay |
| Capacity | Defined 50-user initial-pilot dataset/workload, storage/egress/OTP safety margin |
| UX | Flutter light/dark renders reviewed and 320px/200% text checks passed; full phone walkthrough and approved task/comprehension study remain |
| Future iOS | Build then actual Keychain/biometric/notification/accessibility/financial validation |

## Continuation

Continue the approved working-alpha checkpoints from [alpha progress](../delivery/alpha-progress.md). Reuse successful SQL/crypto experiments; repeat only after relevant changes or a new concern. The user subsequently authorized integrated app implementation; documentation consolidation alone did not. The original prototype remains unchanged. No paid signup/deployment/provider provisioning has occurred.

Recommendations: [technology evaluation](../architecture/technology-evaluation.md), [system design](../architecture/system-design.md), [pilot plan](../delivery/pilot-plan.md).

The first real local UI/financial flow is implemented in app/. Hosted/recovery validation continues separately. Existing server and custom app-lock scaffolds are not certified or connected by this milestone.

Preservation verification: [consolidation manifest](migration-manifest.md). All copied evidence matched the original files, and the prototype hash was unchanged. No completed experiment was rerun.

