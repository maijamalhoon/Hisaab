# Technology evaluation

Status: Flutter/Dart + Drift/encrypted SQLite adopted for the authorized working alpha, backed by desktop and Android-emulator evidence. On 2026-12-01 the user selected Supabase as the database/backend and Vercel for the landing page and APK downloads only. Hosted integration/free operations remain unvalidated. Physical Android performance and iOS acceptance gates are still required. Preserve the comparison rather than reopen product scope.

## Mobile client

| Candidate | Fit for Hisaab | Main cost/risk | Recommendation |
| --- | --- | --- | --- |
| Flutter/Dart + Drift | One Android/iOS UI and domain codebase; custom typography/charts/motion; typed relational local data and migrations | New toolchain; encryption/native key integration must be tested on Redmi 6 and later iPhone | Leading candidate |
| React Native + Expo + SQLite | Mature mobile integrations and a relational local store; viable alternative | JS precision boundaries require discipline; SQLCipher requires native development builds; transaction scope/connection behaviour needs proof | Credible runner-up |
| Kotlin Android + Swift iOS | Direct platform APIs and profiling | Two UI implementations and more duplicated domain/sync maintenance for a small project | Excess initial effort |
| PWA | Easy link distribution and static hosting | Storage eviction, native key/biometric/background differences; would change the approved native experience | Not a substitute for current scope |

No measured claim has been made that Flutter is faster than React Native. Selection rests on the relational/offline/domain/UI fit, pending actual release-build profiling.

Proposed client: Flutter/Dart, Drift, the current documented sqlite3 native encryption route using SQLite3MultipleCiphers, and Riverpod for UI state/dependency composition. Keep money arithmetic in a pure domain module. Durable data and outbox live in the database, not provider persistence.

The encryption integration changed in recent Drift/sqlite3 versions. Do not copy obsolete SQLCipher package recipes. Apply the selected engine's documented configuration and key before queries, verify an actual schema read and ensure wrong-key access fails. Package presence alone is not encryption evidence.

## Backend

| Candidate | Useful properties | Hisaab-specific tradeoff |
| --- | --- | --- |
| Supabase/PostgreSQL | Relational constraints, atomic command transactions, RLS, managed Auth/private Storage, numeric OTP | Custom durable sync; Free SMTP unsuitable; independent backups/egress and session revocation need validation |
| Appwrite | Real atomic transactions and numeric OTP with included generic email | Offline/conflict transport remains custom; free inactivity pause and paid managed backups do not resolve current recovery target |
| Firebase/Firestore | Mature mobile document persistence | Same-document offline LWW conflicts with policy; transactions fail offline; numeric email OTP needs another route; billing dependencies for relevant storage/backups |
| Cloudflare Workers/D1 | Free SQL capacity and included Time Travel window | More bespoke consumer identity/email/sync/security work; object storage checkout requirements; highest integration burden |
| PowerSync with PostgreSQL | Purpose-built sync transport | Free concurrent-client/storage limits are not registered-user capacity; financial conflicts remain application responsibility; extra vendor/integration |

Selected backend provider: Supabase. The recommended integration remains managed PostgreSQL/Auth/private Storage, a thin authenticated command/pull boundary, transactional financial functions and a small number of edge handlers for identity-adjacent operations, deletion and exports. Direct financial table CRUD must remain unavailable to ordinary clients. Vercel serves only the public landing/download site; it is not a second financial backend or complete browser application.

This recommendation does not authorize paid plans or cloud provisioning. Supabase Free is a conditional pilot candidate, not a validated zero-cost solution for all requirements. See [pilot plan](../delivery/pilot-plan.md) and the [backend report](../../experiments/backend/README.md).

## Architecture that avoids a forced rewrite

Keep SQL migrations, explicit schema/command versions, deterministic financial fixtures, portable exports, storage/auth adapters and stable sync contracts in source. Separate hosted-provider integrations from domain rules. Upgrade capacity on measured resource limits; Growth beyond the initial 50 users is not an automatic reason to change frameworks or databases.

Do not add Redis, Kubernetes, Kafka, a second backend runtime, paid sync, an AI service or a marketing full-stack server without evidence. A static landing/demo is sufficient initially. Public standard GitHub Actions runners are a build option; cloud build availability does not validate device behaviour or supply guaranteed backup scheduling.

## Toolchain observations

Windows has Node, Python, Git, Android SDK/platform tools/build tools/system image and Android Studio's JBR. Docker CLI exists, daemon is not running; no Docker configuration was changed. The native PostgreSQL experiment avoided requiring it.

A task-local Flutter stable checkout and Android command-line tools were obtained outside the project under `C:\Users\jamal\Downloads\Hisaab-feasibility\tools`. The existing bootstrap completed during consolidation: Flutter **3.50.1**, Dart **3.14.0**, DevTools **2.61.0**, framework revision `ae9b586f34`. No successful Flutter application build is claimed. The Android command-line ZIP SHA-1 matched the official repository manifest: `57d04f2d75eb8e8fffc5000a987e5de4b5a63e9d`.

Package versions researched, not yet selected/installed for a Hisaab client: Drift 2.35.4, sqlite3 3.9.2, drift_dev 2.35.3, build_runner 2.17.1 and test 1.33.0. Compatibility must be resolved against the actual stable Dart SDK, then pinned with lockfiles. The local backend's pinned versions are in its package manifest/lockfile.

## Remaining focused experiments

1. Prove encrypted Drift/SQLite cold-open, wrong-key denial, WAL/backups, exact integer round trips, migration and atomic projection/outbox persistence on native Android.
2. Build and profile a minimal release harness on Redmi 6: supported ABI/OS, startup, input feedback, save latency, history scrolling, aggregate queries, memory and interruption recovery.
3. Validate actual Keystore/biometric key use and app PIN lifecycle, not only a boolean authentication prompt.
4. Exercise hosted identity/RLS/command grants and multi-device retries/pull recovery.
5. Prove numeric OTP delivery and independent hourly recoverability within zero-budget limits.
6. Later compile/test on macOS/iOS and a physical iPhone before describing iOS as validated.

2026-12-01 evidence update: the existing mobile harness now passes 9 desktop tests covering encrypted persistence, exact amounts, transactional outbox, idempotency, bounds, migration/backup and process termination. Android remains blocked by an incomplete required NDK; no phone result or APK is claimed. See [mobile evidence](../../experiments/mobile/README.md). The project/toolchain moved under `C:\Users\jamal\Downloads\Projects\Hisaab`; earlier absolute paths above are historical.

Subsequent implementation evidence supersedes that Android block: the NDK was completed from Google's checksum-verified archive, the actual alpha APK builds, 23 current desktop tests pass and the native encrypted loan/repayment/reopen scenario passed on an API-36 emulator. See [alpha progress](../delivery/alpha-progress.md). This proves selected functionality, not release performance or hardware-backed biometric protection. The first alpha uses a small ChangeNotifier controller and ListenableBuilder for UI composition; no second durable state store was introduced. Reassess UI-state complexity when later features need it rather than adding an unused persistence mechanism.

Documentation migration does not require repeating the completed PostgreSQL or software cryptography experiments.

Final local-alpha validation on 2026-12-01: 23 desktop tests and a clean analyzer; native encrypted persistence/protected-storage scenario passed independently on Android 8.1/API-27 x86_64. A development-signed universal APK is available for personal test-data use. This supports the Flutter/Drift client choice for the working alpha; backend/free-service/recovery and physical Redmi 6/iOS gates remain as stated. [Evidence](../feasibility/alpha-build-evidence.json).

## Sources

- [Flutter offline-first architecture](https://docs.flutter.dev/app-architecture/design-patterns/offline-first)
- [Flutter installation](https://docs.flutter.dev/install/manual)
- [Drift setup](https://drift.simonbinder.eu/setup/) and [encryption](https://drift.simonbinder.eu/platforms/encryption/)
- [Expo SQLite](https://docs.expo.dev/versions/latest/sdk/sqlite/)
- [SQLite numeric precision](https://www.sqlite.org/floatingpoint.html)
- [Supabase pricing](https://supabase.com/pricing), [SMTP](https://supabase.com/docs/guides/auth/auth-smtp), [backups](https://supabase.com/docs/guides/platform/backups)
- [Appwrite transactions](https://appwrite.io/docs/products/databases/tablesdb/transactions)
- [Firestore offline behaviour](https://firebase.google.com/docs/firestore/manage-data/enable-offline) and [transactions](https://firebase.google.com/docs/firestore/manage-data/transactions)
- [Cloudflare D1 Time Travel](https://developers.cloudflare.com/d1/reference/time-travel/)
- [GitHub Actions billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions)

