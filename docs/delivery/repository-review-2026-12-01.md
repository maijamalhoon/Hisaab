# Repository review — 1 December 2026

Reviewed baseline: [`54ccf4d59034aac5f17d792372f5889a1b1f7cb1`](https://github.com/maijamalhoon/Hisaab/commit/54ccf4d59034aac5f17d792372f5889a1b1f7cb1), published as 0.1.1-alpha. This is an implementation assessment against the [approved scope](../product/scope.md), [acceptance criteria](../product/acceptance.md), decision register and the owner's complete review brief. It does not reopen product decisions or replace the canonical architecture.

**Recommendation: retain the Flutter/Drift client and PostgreSQL direction. Fix the existing financial and person-selection defects first. Connect one fully validated financial flow before expanding the cloud feature surface. The present build is a useful local test alpha, not ready for financial reliance or a 500-user service.**

## Windows continuation and provider clarification

**Implementation follow-up:** R01, R02 and R09 are now repaired in the working tree and covered by normal tests in `app/test/reversal_regression_test.dart` and `app/test/inline_person_test.dart`. The remaining six R03–R08 diagnostic cases stay outside the default suite. Baseline failure evidence below is preserved; it is not a claim that repaired cases still fail. The owner subsequently reduced the initial zero-cost pilot to **50 users**, with funded growth later; historical 500-user sizing observations remain historical comparisons. See the decision register and pilot plan for current limits.

**Subsequent local-finance checkpoint:** R03–R06 are now repaired and promoted to `app/test/domain_regression_test.dart`. All seven W probes pass. R07/R08 now have fail-closed guards in `app/test/sync_guard_test.dart`: rejected/malformed acknowledgments retain pending commands; incoming groups or a changed restoration epoch report an error without discarding records or advancing progress. The canonical projector/rebase/paging protocol and the six SQL scaffold failures remain unresolved. Bills, opening debts/due dates, budget/category creation, investment values and balance corrections now have connected local UI/controller/persistence paths. Saved appearance and the reproduced focused allocation-dialog crash are also repaired. Full normal suite: **61 passing tests**; analyzer clean. Earlier failures/results below remain baseline evidence. [Progress](alpha-progress.md) owns current feature and build status.

This document consolidates the earlier audit from `origin/review/repository-audit-2026-12-01` (`e2df3d7`) with a later Windows review of the same application baseline. The Linux results in the original sections below are preserved earlier evidence, not independently rerun Windows results. Implementation changes after that baseline are described in the follow-ups above; original defect descriptions below are historical reproductions.

The user explicitly selected **Supabase as database/backend** and **Vercel for the landing page and APK downloads only**. Flutter remains the mobile client; a complete browser finance application is outside the current release. Provider choice is settled. Hosted integration, capacity, SMTP delivery and the one-hour recovery mechanism still require evidence. No cloud deployment or paid provisioning follows from this clarification.

The reviewed source contains no Vercel landing-site deployment/configuration or connected Supabase identity client. This review does not inspect external provider accounts or claim whether a separate deployment exists outside the repository.

The Android main manifest also has no `INTERNET` permission; only debug/profile manifests declare it. Add and verify the permission in the merged release manifest when enabling Supabase networking. A working debug build would not establish that the signed release can connect.

New Windows verification (Dart 3.14.0, Node 24.21.0, PostgreSQL 17.12):

- The existing **11 pure-domain tests passed** in a temporary `test` 1.33.0 harness. Only test-runner/import paths were adapted; original assertions and production domain files were unchanged. This is not a rerun of the complete 26-test Flutter suite.
- Subsequently bootstrapped the exact Flutter **3.50.1 / Dart 3.14.0**, resolved the unchanged lockfile with `flutter pub get --enforce-lockfile`, and independently ran the **full 26-test suite on Windows: all passed**. `flutter analyze --no-pub` is clean after correcting the new diagnostic's imports. The earlier **R01–R09 audit specifications all fail on Windows as well**, reproducing all nine baseline defects, including the actual inline-person widget flow and both dormant sync failures. The 11 domain tests are included in the 26; they are not 37 distinct tests.
- Ran the existing Flutter UI capture scenario through a temporary copy with output redirected outside the repository: **one scenario passed**, and seven fresh light/dark/welcome/action/form/destination images were visually inspected. Original tracked images were preserved. These are executed Flutter widgets, not a physical-phone walkthrough. [Windows execution record](../feasibility/review-windows-validation.json) separates all results and limitations.
- **Seven targeted domain probes** reproduce cash-negative reversal, blocked loan reversal after reversed receipt, bill settlement bypass, duplicate obligation replacement, invalid calendar month, ineffective category clearing and contribution-as-valuation-date defects. [Windows results](../feasibility/review-finance-results.json), [standalone runnable probe](../../app/tool/review_finance_probe.dart). IDs W01–W07 are separate from the earlier R01–R09.
- **Six checks of the actual application migration** reproduce missing JSON-claim identity, over-allocation, wrong person/direction, missing revision acceptance, page/head-cursor mismatch and the current account-payload mismatch. [Windows results and limitations](../feasibility/review-scaffold-results.json), [Windows diagnostic](../../experiments/backend/review-scaffold-windows.mjs). Financial checks use a synthetic administrator on localhost; hosted authorization is not established. SQL04 specifically demonstrates that an omitted expected revision bypasses `v_ob.revision <> v_expected_rev` because the comparison is NULL.
- Baseline source fingerprints agree after accounting for LF/CRLF differences. The prototype's Git-content hash still matches the preservation hash. The workspace's separate `index.html` and original prototype remain unchanged.
- No device was connected according to `adb devices -l`. This session does not claim physical Redmi 6/S22, native app-lock, iOS, signed upgrade or hosted-service validation. Existing renders were supplementary evidence; they were not substituted for a phone walkthrough.

Reproduce W01–W07 with `dart run tool/review_finance_probe.dart` from `app/` after the standard dependency setup. The diagnostic exits 1 while invariants fail and is outside the normal test suite. Run `node review-scaffold-windows.mjs` from `experiments/backend` after its locked dependencies are installed; it similarly exits 1 for unresolved invariants and stops its own localhost cluster. Keep original audit scripts/evidence; convert specifications into normal passing regression tests as their defects are fixed.

R09 has now been promoted into a corrected normal regression: the new person must be displayed and the old one absent from review. Its earlier baseline-witness assertion was removed. Cancellation is separately covered and must preserve the original person and draft.

Complete a consistent readable export and independently protected verified restore early: the alpha excludes OS backup and currently has no usable recovery route for its only local copy. Keep the custom Dart cipher inactive; the earlier AES-GCM Node model does not validate it. Preserve the original audit's priorities, with no further product-planning round or provider-selection restart. Vercel can present versioned GitHub Release download links; do not add a second financial backend or a browser app to satisfy the landing/download requirement.

## What was actually checked

Read the hand-written application domain, models, money codec, controller, local persistence, UI, dormant security/sync modules, tests, integration entry, backend migration, experiment implementations/results, canonical product/architecture/delivery/research documents, original HTML, platform configuration, licence and contribution/security policies. The tree contains 183 tracked files, including generated code, fonts, images and platform templates. Archived planning was checked for provenance and superseded decisions; it was not promoted back into active requirements. Generated Drift code is checked through regeneration, not treated as independent business logic.

Independent execution used Linux x64, **Flutter 3.50.1 / Dart 3.14.0**, framework `ae9b586f34`, locked app dependencies, and **PostgreSQL 17.12** in a disposable localhost cluster. Only synthetic records were used. No cloud resources were provisioned.

| Check | Observed result | Limit |
| --- | --- | --- |
| Existing `flutter test --concurrency=1` | **26 passed**, exit 0 | Host domain/widget/encrypted-file tests; not native phone validation |
| `flutter analyze` | Clean | Static analysis cannot establish financial correctness |
| Additional [baseline audit specifications](https://github.com/maijamalhoon/Hisaab/blob/e2df3d7fa9c314861b6cb5cf9c79cf49e2c83899/app/tool/review_findings_test.dart) | **9 failed**, reproducing R01–R09 below | Historical baseline diagnostics; promoted regressions and subsequent repairs are described above |
| Actual Flutter widget rendering | **1 scenario passed**, seven light/dark/welcome/action/form/destination renders inspected | Headless Flutter rendering, not an installed Android walkthrough |
| Unapplied migration on actual PostgreSQL | Applied; identity/privilege/contract/allocation/paging/deletion problems reproduced | Local SQL harness, not hosted JWT/OAuth/PostgREST verification |
| Capacity sample | 1,000 real expense commands measured | One synthetic vault; no concurrency, 500-user load or backup benchmark |
| GitHub state | One unprotected `main`; no PRs/issues or Actions runs at review time; both alpha releases exist | A point-in-time repository observation |
| Original HTML | SHA-256 remains `66e8d232c131036dc66eed7fdf2d9a1f5cbb4c27715d5c38bbd24a29fca32955` | Preserved design/migration reference |

The host initially received an expired/failed GitHub asset response from the SQLite build hook. Fetching the same official asset with a fresh URL and verifying its SHA-256 against the package's embedded hash allowed the unchanged encrypted engine to run. No plaintext SQLite substitution or dependency upgrade was used.

**Not independently tested here:** APK build/install/signature, Android native runtime, physical Redmi 6/S22, signed upgrade, hardware key/biometric policy, notifications, iOS, hosted authentication/authorization, real multi-device synchronization, recovery or deletion lifecycle. Earlier API-27/API-36 checks and the owner's S22 report remain historical, version-specific evidence. No usability study or measured release performance is claimed.

## Requirement coverage

“Domain only” means callable business logic/fixtures, not a complete user-facing feature. A table/model/file does not count as a working product capability.

| Requirement | Implementation at the reviewed commit | Remaining gap |
| --- | --- | --- |
| Multiple bank/cash/savings/investment accounts | Working creation, opening balances and histories | Editing/archive/corrections UI; investment-specific behaviour |
| Income, expenses, owned transfers | Connected UI and atomic local writes; exact money | Transfer review omits destination; temporal/edge validation needs expansion |
| New loans, partial/full repayments, separate opposite debts | Working UI, allocation editing, explicit excess confirmation; baseline tests pass | R01/R02/R09; richer allocation/history explanation |
| Existing debts, reimbursements, forgiveness | Domain functions and fixtures | No complete controller/composer/detail routes |
| One-time bills | Domain creation/payment/category rules | No usable bill workflow; R04 and temporal validation gaps |
| Monthly budgets/custom categories/refunds | Domain and combined fixture group | No user-facing budget management/history/alerts/refund flow; R06; refund has no original-purchase link |
| Investment contributions/withdrawals/dated values | Transfers and domain valuation | Valuation UI/history/stale-date disclosure; R05; contribution incorrectly refreshes `lastValuationDate` |
| People | Standalone/inline add, optional relationship, search, filters, both directions, histories | R09; edit/archive/restore, customizable avatars/photos; current avatar renders initials and colour |
| Dashboard/charts | Bank & cash, gross debts, net worth, radar and interactive positive-account ring | Budget progress, useful dated insights, valuation age; savings/investment visibility needs refinement |
| Landing/onboarding/demo | Honest local welcome, currency choice, isolated ephemeral fictional demo | Public landing/source/privacy/help links and authenticated contextual onboarding |
| Email OTP/Google, sessions/recovery | **Absent from the enabled app** | Whole identity lifecycle, account linking and secure session integration |
| Profile, optional PIN/biometrics | Random person colour; protected local database key | User profile/avatar/photo; no connected PIN/biometric lock; dormant custom crypto is not validated |
| Themes/accessibility/feedback | System light/dark; text scaling, labels, reduced-motion handling, optional persisted haptics | Manual theme preference, complete semantics/contrast/touch/keyboard coverage, screen-reader and phone testing |
| Reminders/sounds/snooze/budget notifications | Reminder table and domain alert events only | Scheduling, permissions, reconciliation, privacy previews and settings |
| Offline and multiple devices | Durable single-device local recording and outbox | No authenticated offline lifecycle, editing/rebase/transport/conflict UI; R07/R08 |
| Export/import/restorable backups | **Absent from enabled product** | Readable export, consistent encrypted backup, preview/deduplication and verified restore |
| Account deletion/one-hour RPO | Design and a limited SQL deletion marker | Immediate revocation on every path, purge/files/backups, deletion-safe restore and monitored independent recovery |
| MIT/Android direct installation | MIT and GitHub debug prereleases verified in source/API metadata | Production signing, update identity/migration, support/privacy and low-end release validation |

The latest HTML already includes account movement through `apply()`. Do not repeat the old snapshot's “loans never update accounts” finding as a current prototype defect. Its person totals still net opposite directions and its snapshot replacement/import/deletion rules remain unsuitable for the native financial model. Preserve the visual reference; do not reuse its persistence engine.

## Reproduced defects

Priority means impact and when the code becomes reachable. Dormant scaffold problems are blockers **before enabling those components**, not evidence of a currently exposed service.

| ID / priority | Reproduction and observed result | Required correction |
| --- | --- | --- |
| **R01 / high, enabled** | Lend 200; receive 50; reverse receipt; reverse original loan. Last action still throws `ambiguous_reversal`. `hasLaterActivityOn` counts the compensating reversal as new active payment activity. [Engine](../../app/lib/domain/ledger_engine.dart#L1432) | Determine remaining effective dependencies, including reversal chains. Preserve history without permanently trapping a corrected loan. |
| **R02 / high, enabled** | Cash 1,000; income 100; spend 1,100; reverse income. Cash becomes **−100** without review. Reversal's `adjustAcc` checks int64 bounds but bypasses account-kind constraints. [Engine](../../app/lib/domain/ledger_engine.dart#L1418) | Validate the complete resulting linked state; reject or explicitly resolve the dependent inconsistency before committing. |
| **R03 / high before import/sync** | Two new loans of 200 and 300 use the same obligation ID. Cash falls by 500 but receivable is overwritten to 300; wealth falls from 1,000 to **800**. [Engine](../../app/lib/domain/ledger_engine.dart#L752) | Reject duplicate creation identities for all obligation/bill/excess constructors. Current UI generates random IDs, so ordinary collision is not claimed. |
| **R04 / high before bills UI** | Explicit generic settlement allocation targets a person's 100 Food bill. It closes and cash falls, but Food spending remains **0**. Suggestions exclude bills; validation does not. [Engine](../../app/lib/domain/ledger_engine.dart#L869) | Reject bills in generic loan settlement or route them through bill-payment semantics atomically. |
| **R05 / high before valuations UI** | Value 200 dated Nov 20; enter earlier value 150 dated Nov 10. Current value becomes **150** and latest date moves backwards. [Engine](../../app/lib/domain/ledger_engine.dart#L1289) | Recompute by effective date with subsequent movements, or reject unsupported backdating clearly. A contribution must not masquerade as a fresh confirmed total valuation. |
| **R06 / medium before budgets UI** | Month-only limit 1,500, then This and future months 2,000 for the same month. Current month stays **1,500**, following month becomes 2,000. [Engine](../../app/lib/domain/ledger_engine.dart#L289) | Supersede the selected month's older override when applying the newer edit; preserve earlier months. |
| **R07 / critical before sync** | Pull returns no delivered groups but high watermark 101. Coordinator commits cursor **101** anyway. It never applies any received groups. Actual SQL pagination also returned latest 5 while delivering only groups 1–2. [Sync](../../app/lib/sync/sync_service.dart#L209) | Apply complete canonical groups, acknowledge/rebase pending intent and advance only through applied groups in one transaction. Implement pagination, snapshot and restore-epoch handling. |
| **R08 / critical before sync** | Transport returns `status: rejected`; outbox and journal become **accepted**. Every non-`review` status is treated as success. [Sync](../../app/lib/sync/sync_service.dart#L144) | Explicit response schema/status validation; fail closed on rejected/malformed responses. Retain retry/review state and provenance. |
| **R09 / high, enabled UI** | Open loan composer with Existing person selected; Add someone → New friend; review. Dialog still identifies **Existing person**. `_person ??=` prevents selecting the new record. [Form](../../app/lib/ui/forms.dart#L731) | Return/select the created person's ID explicitly. Review must identify the intended counterparty before save. |

Additional directly exercised domain gaps: impossible budget month `2026-13` is accepted; a bill can be paid before its creation; clearing a bill's category with `null` retains the old category because `copyWith` uses `??`. Recategorization also overwrites the old entry without appending the supplied operation/provenance. Fix these with the corresponding feature; a single broad happy-path fixture is insufficient evidence for every B01–B14 edge.

### Backend scaffold: do not connect as-is

The older isolated `experiments/backend/schema.sql` is a different, narrower implementation. Its 11 passing cases do not certify `supabase/migrations/202612010001_hisaab_core.sql`.

The [new scaffold diagnostic](../../experiments/backend/review-scaffold.mjs) confirmed:

- A freshly created `authenticated` role has no `hisaab` schema usage. Functions retain default PUBLIC execution privileges. Declare a narrow executor owner, explicit grants/revocations and fixed safe search paths; do not solve this by granting generic financial-table writes.
- With modern `request.jwt.claims` JSON only, `actor()` returns null. It reads legacy `request.jwt.claim.sub`, despite its comment mentioning `auth.uid()`. Use the managed verified-identity boundary, isolate standalone test mapping, then test real JWT/session propagation.
- The actual client's create-account payload is rejected (`amount_must_be_integer_string`). Local camelCase fields, generated IDs, `receive`/`repay`, null/default allocations and missing expected revisions do not match SQL's snake_case/`settlement` contract. `set_currency`, reversals and most approved commands are unsupported.
- Settlement accepts allocation total exceeding payment, and does not require targets to match the requested person/direction. A synthetic 100 payment consumed a 200 receivable belonging to another person, changed cash in the opposite direction, and returned **accepted** with negative `excess_minor`. Complete all validation before mutation, with the same fixtures used for Dart.
- Change groups contain receipt summaries rather than complete reconstructable financial changes. There is no bootstrap snapshot, conflict-resolution command or restore protocol.
- After deletion marking, owner-only RLS still permits reads **if SELECT access is granted**. This was tested with a diagnostic read grant after first inspecting the unmodified permissions; it is not a claim of an existing deployed exposure. No session/device revocation, private-file policy, purge worker or backup erasure exists.

PostgreSQL 17.12 reproduced these findings; an earlier disposable 19.0 run showed the same initial failures. Neither run used hosted Supabase or proved cross-user access safe/unsafe through its real API.

## Engineering and experience assessment

**Preserve:** pure BigInt money logic, strict complete parsing and date checks, currency locking, atomic local projection/outbox transactions, stable operation IDs in forms, immutable-style transitions, separate gross debts, reviewed excess splits, encrypted SQLite with real schema read before use, key-loss preservation, system theme/reduced-motion support, fictional demo separation, bundled typeface and licences. These are substantial working assets.

**Strengthen the existing modules:** models expose mutable collections despite the immutable contract; local SQL lacks actual relationship/check constraints even though foreign keys are enabled; command intent can differ from the supplied application closure; all state/history is loaded for every mutation. There is no canonical replay/reconciliation implementation. Account/person detail and main lists eagerly build many rows; repeated person summaries scan obligations. Profile first with declared realistic datasets; then introduce targeted queries, indexes and lazy lists where measurements justify them. A successful bounded-write test does not establish bounded reads or frame times.

Keep the current small controller unless real UI-state complexity warrants another abstraction. `flutter_riverpod` and `local_auth` are currently unused by enabled flows; remove/defer unnecessary dependencies when their owning feature is settled. `material_ui` in this toolchain is the official Flutter Material library, not an arbitrary third-party UI kit; its presence alone is not a reason to replace it.

**Security:** the enabled app is one fixed local owner, not authenticated multi-user isolation. The key round-trip is useful evidence, not hardware-backed or biometric-gated proof. No lifecycle lock/background-preview protection is implemented. Keep the dormant `VaultKeyService` disabled: it hand-builds a HMAC/XOR stream, PBKDF2 and envelope protocol, with synchronous KDF work, unbounded imported iteration parameters and incomplete lifecycle support. The separate AES-GCM experiment does not validate that different Dart implementation. Use maintained authenticated-encryption primitives and native auth-bound key access, then test interruption, key invalidation, account switching and recovery. No E2EE promise is justified or required.

**UX observations and recommendations:** actual widget flows and seven renders show a clear hierarchy, friendly colour, readable labels and an honest local-save promise. Premium polish still needs work:

- Keep purple, Bricolage, warm colours and the three destinations. Reintroduce selected custom icon character; most current icons are standard Material symbols. Vary dense history/list surfaces instead of repeating the same large asymmetric card everywhere.
- Ordinary expense entry requires chooser → form → review dialog → Record. Test a faster direct-save route with readable feedback/recoverable correction, while retaining explicit split/important-change confirmation. This is a design recommendation, not a measured task-time improvement.
- Transfer review must show **from and to**, amount/date and meaningful context. Payment review should identify each allocated obligation, original/remaining amount and excess outcome, not only a settlement total or repeated date.
- People/account details need edit/archive and useful action labels. Same-date loan allocations need identifiable titles. Opening an account's Record money action currently defaults to Spent; align contextual entry with the global chooser.
- The welcome's decorative columns and hero arrow add little financial meaning; make an apparent action work or remove it. Put first useful action/demo access ahead of decoration on shorter screens.
- Theme choice, error recovery and loading exist only partially. Complete TalkBack, keyboard-open forms, long names/amounts, 200% detail dialogs, privacy previews and real-device reduced-motion checks. Existing 320px tests cover selected destinations, not comprehensive accessibility. Entry-detail sheets use an unscrollable column and need long-content coverage.

## Efficient completion order

Continue the authorized work as a single prioritized backlog; no new product-planning phase is needed.

1. **Repair current trust failures.** Fix R01/R02/R09 and transfer-review clarity; move each corrected audit specification into `test/`. Add dependency-chain/negative controls and randomized financial invariants. Complete a consistent export/verified restore early so local personal use has a recovery route. Preserve keys/operation IDs and plan migration from the `.alpha` app identity before switching release identity.
2. **Prove one connected vertical flow.** Define one versioned command/result/change-group contract, including IDs, exact strings, dates, expected revisions, explicit allocations and statuses. Use shared golden input/output fixtures in Dart and SQL; implementations remain separate and must agree. Harden executor privileges/managed identity; connect account → person → loan → receipt → restart/pull on an isolated test service. Retain outbox IDs during migration and never blindly upload the fixed local alpha owner as an authenticated account.
3. **Make that flow reliable across devices while completing local features.** Add atomic incoming-group application and pending rebase, lost-ack retries, pagination/snapshot/epoch recovery, and explicit conflict review. Exercise the two-600-against-1,000 case, deletion and interrupted saves. Extend the same tested boundary to bills/budgets/refunds, existing debts/reimbursements, dated investments, editing/archive and notification reconciliation; fix R03–R06 as those paths become reachable. Avoid building every screen against an incompatible backend first.
4. **Validate operational feasibility before external financial reliance.** Prove real numeric OTP/recovery delivery, secure session/lock lifecycle, private files, immediate revocation and 30-day erasure. Restore an independently encrypted database/files/receipts backup into an empty environment, replay deletion controls, and measure actual recoverable checkpoint age against the approved hour. A proposed incremental export design is not achieved disaster recovery.
5. **Polish and distribute through measured checkpoints.** Profile signed/profile or release builds on the actual Redmi 6; measure feedback/save/startup/frame/memory behaviour, signed upgrades and offline interruptions. Use task/comprehension/accessibility testing already specified in acceptance. Add reproducible CI for analysis, generated-code drift, default financial/widget tests and backend adversarial tests; protect the reviewed branch once checks exist. Expand gradually within measured quotas; validate iOS later on macOS/real hardware.

## Zero-budget capacity: measured caution

The scaffold's table/index size increased from **385,024 to 1,671,168 bytes** after 1,000 actual synthetic expense commands: **1,286.144 bytes per operation** across its financial tables, receipts and feed. Linear extrapolation to 500 users × 1,000 operations is approximately **643 MB**, already above the advertised 500 MB free database allowance, before other workloads. This is a sizing illustration from one small dataset, **not** a forecast, concurrency result or proof that a particular cohort will exceed quota. Index fill, vacuum/update churn, payload size, migrations and retention change it. Avatars, network egress and recovery copies were not measured.

Current official Supabase documentation still lists 500 MB database, 1 GB file storage, 5 GB ordinary egress and inactivity pausing. Default email is team-only and currently two messages/hour; real OTP requires a tested custom sender. Managed daily backups are paid-plan features and omit Storage object bodies; they do not satisfy the approved one-hour requirement.

Supabase is now the selected backend; free-operation feasibility remains conditional on evidence. Measure receipts/feed/history growth and backup egress; establish safe snapshot/feed retention and long-offline/idempotency policy before compaction. Stop enrollment with headroom instead of dropping accepted writes or history. A stack switch merely for free email is not technically justified by this review. No configuration has yet demonstrated all approved requirements at zero cost for 500 users; continue personal synthetic development without claiming that guarantee.

## Evidence and sources

[Machine-readable observations](../feasibility/repository-review-evidence.json) distinguish independent checks from historical claims. The nine-failure client reproduction belongs to the archived audit branch at `e2df3d7`, where `flutter test tool/review_findings_test.dart --concurrency=1 --reporter expanded` can be run against that baseline. In the current tree, repaired cases are in the normal `test/` suite; do not expect the historical failures to remain. Run the scaffold diagnostic after `npm ci` in `experiments/backend` using `node review-scaffold.mjs`. It creates/stops/removes its own synthetic cluster and prints observations; completion is not certification.

Relevant official sources rechecked 1 December 2026, beyond the preserved [evidence register](../research/evidence.md):

- [Drift encrypted NativeDatabase configuration](https://drift.simonbinder.eu/platforms/encryption/) — retain the current SQLite3MultipleCiphers hook and verify keys/native behaviour.
- [PostgREST transaction/request claims](https://docs.postgrest.org/en/stable/references/transactions.html#request-headers-cookies-and-jwt-claims) — JSON claim propagation, not the scaffold's assumed legacy setting.
- [PostgreSQL SECURITY DEFINER guidance](https://www.postgresql.org/docs/17/sql-createfunction.html#SQL-CREATEFUNCTION-SECURITY) — safe search path and explicit execution grants; RLS alone is not a complete command boundary.
- [Android Keystore](https://developer.android.com/privacy-and-security/keystore) — authentication policy must govern cryptographic key use; hardware properties require inspection.
- [Flutter profiling](https://docs.flutter.dev/perf/ui-performance) — physical-device/profile evidence for performance, not debug APK size or host widget timings.
- [Supabase pricing](https://supabase.com/pricing), [SMTP](https://supabase.com/docs/guides/auth/auth-smtp), [backups](https://supabase.com/docs/guides/platform/backups) — current quotas and recovery/email limitations above.
- [Android outside-store verification](https://developer.android.com/developer-verification) — check applicable regions/devices as distribution grows; direct APK delivery does not imply Play Store publication is needed now.

This review changes evidence and implementation priorities, not approved scope. Application financial/security/sync code and the original prototype have not been repaired or rewritten by this assessment.
