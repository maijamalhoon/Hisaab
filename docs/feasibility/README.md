# Feasibility status and experiment evidence

Updated 2026-11-30. Scope approval is separate from observed results.

## Completed evidence

| Experiment | Observed result | Supports | Does not prove |
| --- | --- | --- | --- |
| [Native PostgreSQL](../../experiments/backend/README.md) | **11/11 passing**, PostgreSQL 17.12 Windows x64, Node v24.19.0 | Real concurrent transactions, RLS/grants, idempotency, exact integers, retained conflicts, rollback and ordered cursor; sequence-race negative control | Hosted Supabase/JWT/session/email, complete ledger, mobile sync, load or backups |
| [Vault envelope model](../../experiments/security/README.md) | **23/23 passing**, Node built-in crypto | Random-key envelopes, tamper/context rejection, independent routes, PIN replacement and synthetic backup/sealed-pending mechanics | Native Keystore/Keychain/biometrics, encrypted SQLite, power loss or mobile PIN resistance |
| Prototype audit | Earlier source snapshot fully reviewed | Source-defined screens/actions/calculations/source-colour contrast | Current native rendering or user-study results |

Scripts, results, reports and lockfiles were copied byte-for-byte from isolated experiments. They were not rerun merely for documentation migration. Dependencies, runtime clusters and toolchain binaries were excluded.

## Observed environment

Windows/PowerShell with Node, Git and Python. Android SDK at `C:\Users\jamal\AppData\Local\Android\Sdk`, with platforms/build tools/system image. Android Studio JBR reports OpenJDK 25.0.2; compatibility with a future Gradle build is not established.

ADB originally showed no connected device; no configured AVD was observed. User owns Redmi 6; actual OS/ABI/memory/security/biometric capabilities remain unmeasured. No Mac/iOS device was inspected.

Docker CLI exists, daemon is not running and was not reconfigured. Native PostgreSQL used localhost and was stopped. No cloud resources or OS services were created.

Flutter stable checkout and verified Android command-line tools were obtained in the separate feasibility tools folder. The existing bootstrap completed during consolidation: Flutter **3.50.1**, Dart **3.14.0**, DevTools **2.61.0**, framework revision `ae9b586f34`. No successful mobile application build is claimed.

## Remaining evidence

| Area | Required next proof |
| --- | --- |
| Flutter toolchain | SDK initialization completed; compatible Android application build configuration still needs proof |
| Drift/native SQLite encryption | Wrong-key denial, encrypted WAL/backups, migrations and exact minor-unit round trips |
| Local outbox | Projection/operation/outbox atomicity, termination/restart, pending retention |
| Redmi 6 | Real OS/ABI/key inventory, release performance, native lock/key lifecycle and signed upgrade retention |
| Full finance | Shared golden fixtures for all acceptance cases, multiple allocation/bills/refunds/budgets |
| Multi-device transport | Lost acknowledgment, reconnect/paging/snapshot/conflict review/lifecycle |
| Hosted authorization | Verified identity/session propagation, direct mutation denial, live access revocation and files |
| Free OTP | Real numeric delivery/expiry/resend/recovery, abuse and quota behaviour |
| Recovery | Independent encrypted restore, actual checkpoint-age monitor, exact records/files and deletion replay |
| Capacity | Defined 500-user dataset/workload, storage/egress/OTP safety margin |
| UX | Rendered walkthrough and approved task/comprehension study |
| Future iOS | Build then actual Keychain/biometric/notification/accessibility/financial validation |

## Continuation

Resume unfinished native persistence/build work from existing setup. Reuse successful SQL/crypto experiments; repeat only after relevant changes or a new concern. No full app implementation, prototype changes, paid signup, deployment or provider provisioning follows from documentation consolidation.

Recommendations: [technology evaluation](../architecture/technology-evaluation.md), [system design](../architecture/system-design.md), [pilot plan](../delivery/pilot-plan.md).

Preservation verification: [consolidation manifest](migration-manifest.md). All copied evidence matched the original files, and the prototype hash was unchanged. No completed experiment was rerun.

