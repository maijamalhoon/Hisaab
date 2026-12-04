# Working alpha: execution and progress

Updated 2026-12-03. User authorized implementation after confirming the complete approved product context. [Product scope](../product/scope.md) remains the full target. A checkpoint is not a reduced replacement scope.

## Current source: completion branch (0.2.0+5, unreleased)

The owner requested the entire approved app, professional GitHub/code/architecture maintenance, then a screen-by-screen/user-flow UX audit with playful purposeful motion. Sequence remains **app/code first → existing Supabase/provider setup → connected Redmi/final testing**. Owner-assisted email/Google configuration has begun; physical acceptance waits for the relevant build. [Open pilot acceptance tracker #2](https://github.com/maijamalhoon/Hisaab/issues/2) preserves the remaining work; it does not reduce the scope.

### Independent recovery source and B2 setup — 2026-12-03

The private B2 bucket and scoped 90-day writer key now pass the real Node
adapter's read-only preflight: exact account/bucket/prefix, private access,
disabled Object Lock, explicitly readable absent replication, and saved 26-day
hide/one-day delete lifecycle rules. The master secret was used only in the
owner's hidden local prompt; the new narrow credential is DPAPI-protected outside
Git. Existing zero-dollar caps are unchanged. No financial object is uploaded.
[Hosted observations](hosted-recovery-2026-12-03.md),
[source-bound preflight](../feasibility/b2-private-preflight-2026-12-03.json),
[owner workflow](../../supabase/operations/B2-OWNER-SETUP.md).

B2 exact-file-ID readback, authenticated SHA-256 references, complete version
inventory and expired all-version deletion have 13 synthetic HTTP groups.
The adapter recognizes explicitly authorized empty replication using the
provider SDK's semantics; unknown/filtered/configured settings still fail.
The existing S3 versioning rejection is unchanged. B2 has no conditional-write
facade. The explicit B2/D1 transport now connects encrypted exact-version
references and atomic D1 head/restore generation to the operations worker.
[ADR 0005](../architecture/adr/0005-b2-version-aware-archives.md).

The bounded Node/Deno control client binds every request to project/registry
identity and connects the encrypted journal through explicit D1 selection in
operations and Edge source. Eleven Worker and eight client/journal groups cover
real local SQLite, primary reads, encrypted readback, scoped creation/CAS,
pagination, stale/missing settings and outages. The latest local operations suite
passes **82 tests**, including eight Windows helper and two inspection privacy
groups. Frozen-lock Edge typecheck and four actual-handler HTTP
groups pass. Checkpoint `24e2699` passed the complete
[CI run 47074909883](https://github.com/maijamalhoon/Hisaab/actions/runs/47074909883),
including Windows DPAPI checks and universal Android verification.
[Control protocol](../../recovery/control/README.md).

The dedicated Free D1/Worker control service is now deployed with stable registry,
protected role tokens and an initialized encrypted journal. Live role/identity
checks and disposable encrypted-reference readback/removal passed. Its first
22 synthetic requests reported CPU P50 1.22 ms/P99 2.76 ms and zero runtime errors;
this is not pilot capacity evidence. Production archive publication, scheduled
capture and an independent monitor remain unfinished. A live disposable 142-byte
B2 encrypted probe passed exact-ID readback after hiding and all-three-version
deletion; subsequent complete inventory found zero versions. No financial data
or healthy production head was written. Current-revocation restore, all-copy retention and measured
free capacity remain gates. Auth/sync readiness flags remain false; no achieved
RPO, physical acceptance, release or merge is claimed.

The isolated Vercel recovery job now has a protected READY Preview and one
inactive 15-minute private-function schedule in the owner-verified Hobby account.
Five job groups and an eleventh real PostgreSQL contract verify configuration,
retries, cancellation and transaction rollback. It has no live DB credential or
production promotion. The current hosted Hisaab inventory still has only the
three original migrations, 13 RLS application tables with zero financial rows,
two Auth users and zero sessions. The owner-only database password step and
pre-migration recovery copy remain pending. [Job runbook](../../recovery/job/README.md).

### Access recovery and hosted authentication — 2026-12-03

Forgot PIN now builds a separate encrypted physical copy with a new PIN after
valid backup-key proof, or fresh exact-owner OTP proof for accepted online
records. The original key, lock and pending intent remain; protected selection
tracks active/sealed/staged copies, and Locked copies offers original-PIN
backup/export without starting sync. The complete Windows **181-test** suite
and clean analysis passed. Four Deno HTTP groups and frozen-lock typecheck pass,
including owner-bound pull responses. [Implementation/evidence and remaining
gates](access-recovery-2026-12-03.md), [ADR 0004](../architecture/adr/0004-separate-recovery-vault.md).

Brevo SMTP, eight-digit/ten-minute numeric templates and one owner Gmail Inbox
delivery are confirmed. Google External/Testing configuration has one owner test
user, identity-only scopes, a matching saved Supabase client and successful PKCE
routing preflight. These do not prove native login/code verification or hosted
sync/recovery. [Provider evidence](hosted-auth-2026-12-03.md). Readiness flags
remain false; no canonical deployment, new APK release or merge is claimed.

Committed recovery/provider checkpoint `5ee46f8` passed the complete
[GitHub CI run 47059174817](https://github.com/maijamalhoon/Hisaab/actions/runs/47059174817),
including universal Android release verification. The later owner-supplied
Outlook delivery attempt hard-bounced with Microsoft's mailbox-unavailable 550;
the owner chose to proceed with Gmail. It is not an Outlook delivery pass.

The published download is still 0.1.3. The 0.2.0 source is under review on `feature/finance-completion-2026-12-02`; it is not a hosted deployment or a final release. The earlier sections below are historical evidence for their labelled versions.

| Area | Current source and automated evidence | Remaining acceptance |
| --- | --- | --- |
| Refunds/reimbursements | Real recording/review forms; 1,200 paid / 800 receivable / 400 personal expense, principal receipt excluded from spending; refund reduces receipt-month category expense | Physical task walkthrough and complete screen/user-flow audit |
| Editing/archive | Account/person/category edit and restore, transaction archive/recategorization audit markers; atomic reversal + replacement; archived selections safely invalidated in open forms | Physical interactions, gestures and complete empty/error-state review |
| People/profile | Eight bundled circular portraits plus private bounded 120px PNG upload, colour choice/removal, person/profile edit, sync and encrypted-backup round trip | Native photo picker/removal, onboarding and user-flow polish |
| Offline/sync | One shared Dart interpreter locally/replayed/compiled on server; automatic retry/resume, canonical projection, deduplicated operation receipts, stale-edit review and visible states; original-currency safeguard | New migration/Edge deployment, actual hosted JWT checks, reconnect/lost-response and two physical devices |
| PIN/biometrics | Four/six-digit optional PIN, protected policy and persisted backoff; Android strong Keystore CryptoObject integration, background/restart gate; pending authentication invalidated on actual background | Redmi secure biometric/enrollment/cancel/restart and key-recovery proof; iOS build/runtime unverified |
| Authentication | Eight-digit OTP/autosubmit screens, managed protected session/PKCE and Google OAuth entry | Actual provider delivery, expiry/replay/autofill/Google/recovery; readiness flags remain false |
| Notifications | Reminder persistence/privacy/reschedule, locked destination handling, one-hour snooze action, deduplicated 80%/100% budget alerts | Physical permission, delivery/reboot/tap and Xiaomi behavior |
| Recovery/deletion | Schema-1 retention, portable backups; changed-owner encrypted archives with verified publication/readback, receipt-only change detection, weekly refresh, retry/health, retention and independent restore generations; independent journal-first deletion, connected-device cleanup, periodic finalization retry and 30-day purge primitive | Provision independent runtime/storage/monitor; identity recovery/hosted current revocation journal; hosted **RPO ≤1h** and all-copy retention drill; native new-device/old-install migration |
| Insights | Recorded monthly comparison only with enough actual data and matched elapsed days; hidden-amount privacy | Screen-level understanding/usability review |
| UI/UX/accessibility | Purple identity and actual new screen renders; selected 320px/200% text, reduced-motion, touch-target/contrast checks; corrected usable amount prefills and shared-cost review | Native TalkBack/full contrast, real keyboard/gesture/OEM behavior, physical performance and final task feedback; defined widget audit below completed |
| Release/operation | External production signing configuration, optimized Android build path, schema migration regression and synthetic 50-user isolation | Safe physical upgrades, representative capacity/egress, lower-end performance and Vercel landing/download verification |

### Verification at this source checkpoint

- Clean Flutter analysis and **156 normal unit/widget tests passed in GitHub CI** on Windows, Flutter 3.50.1 / Dart 3.14.0. Includes currency conflict, failed-pull review visibility, foreign-device accepted backup restore, archived/missing open references, in-flight PIN/biometric background invalidation, live-edit draft/confirmation, write-off and future bill-category regressions.
- **10 PostgreSQL contract groups passed** against native PostgreSQL 17.12, including exact int64 compiled-engine behavior, 50 sequential synthetic owner-isolation round trips, immediate deletion/revocation and authenticated recovery primitives. This is not a 50-user load/capacity benchmark. [Evidence](../feasibility/canonical-sync-results.json).
- Deno 2.9.6 frozen-lock typecheck and **4 actual handler HTTP groups passed**, including CAS concurrent commands, lost response/deduplication, stale/invalid/currency/epoch review revoked-session denial, independent journal outages/readback failure and database rollback/fresh-session deletion denial. Auth/PostgREST are synthetic localhost adapters. [Evidence](../feasibility/edge-http-results.json).
- Actual Flutter [shared review](../assets/completion/shared-review.png), [management](../assets/completion/manage-records-dark.png), [lock](../assets/completion/pin-lock-dark.png) and [spending](../assets/completion/actual-spending.png) captures use fictional records. They are not physical-phone screenshots or a complete visual audit.
- The earlier 0.2.0+5 signed universal release-mode APK is 67,005,517 bytes (about 63.9 MiB), minSdk 24/targetSdk 36. Signature, package/version, non-debuggable mode and complete Flutter/encrypted-SQLite runtimes for ARMv7, ARM64 and x86_64 verify. [Exact artifact/source fingerprints and viewport inventory](../feasibility/completion-ui-checkpoint.json). It predates the live-edit follow-up; it is not published or installed. Provider readiness flags remain false. Earlier ARM64/intermediate hashes must not be attributed to this artifact.

### UI/UX and responsive iteration

The [screen/user-flow audit](ui-ux-audit-2026-12-02.md) applies the owner-supplied checklist. The expanded **52 screen/dialog states** render at normal size and 200% text, including additional 280×640, 320×568, 600×960 and 844×390 passes. The renderer checks reachable taps and scrollable lower sections, with missed taps treated as failures. Normal regressions cover eight viewport sizes (280–840px plus landscape), safe areas, keyboard/orientation draft retention, retained tab/search position and filter recovery. [Latest visual-first evidence and exact source hashes](../feasibility/visual-first-checkpoint.json) remain separate from the earlier signed APK checkpoint.

Unnecessary decorative dots/bobbing, the first-use illustration block, functional hero decoration and repeated sync explanations were removed. Navigation is a plain footer; shared layout tokens govern default padding, widths and radii. Short optional motion remains on brand arrival, tab/press response, actual budget progress and confirmed saves. Amounts remain exact throughout. Conflicts take priority over “Up to date”; successful replacement clears its review and cancellation retains it.

People and profile use circular uploads or eight offline illustrated choices, with colour selection and a Surprise me action. Original generated artwork, stable catalog mapping and the exact prompt are documented in `app/assets/avatars/README.md`. Choices survive command sync and portable restore. [Actual avatar chooser](../assets/ux/avatar-choices.png) and [People screen](../assets/ux/people.png) use fictional records.

The owner's later instruction removes explanatory paragraphs throughout the app. Welcome/auth, empty states, settings, profile, financial reviews, budgets, reminders, sync, lock and backup/data screens now use short labels and visual facts. Shared-expense review uses account/person icons and separate expense/receivable values; write-off uses remaining debt, cash change and signed net-worth change. Repeated hints and status explanations are removed; concise validation and confirmation choices remain. The approved scope records this direction explicitly.

This completes the defined code/widget audit, not every physical/OEM condition or subjective user acceptance. Production provider flags remain false and no APK has been published/installed in this iteration.

### Live-edit follow-up

A two-device regression reproduced an open person draft silently overwriting an incoming edit. Account/person/category/profile forms now freeze the displayed revision, and budget dialogs retain the original rule version, including the first-limit case. A stale save retains the draft, preserves incoming details and creates no outbox mutation. Keep draft cancels reload; Load latest reads the newest state after confirmation, including further updates arriving while that confirmation is open. Unchanged record/profile forms disable Save and avoid an unnecessary discard prompt.

Balance/value confirmation captures the reviewed account revision so incoming activity cannot silently change the adjustment delta. The draft stays available for another explicit review. A profile-photo restart regression also prevents a removed image from reopening as an invalid empty data string. These nine additional regressions extend the earlier 113-test checkpoint; they do not establish hosted/native acceptance or update the older signed artifact's source fingerprint.

The subsequent draft/reference pass reproduced a USD draft being saved as PKR during first bootstrap. Financial drafts now freeze their original currency and reject that mismatch without creating a money mutation; account/bill/budget regressions cover it. Confirmation dialogs retain reviewed reference IDs, so a live selection refresh cannot silently change or uncategorize the confirmed command. Shared domain validation now rejects newly selected archived categories, while existing bills can still be paid with their original category. Reversed bills and rejected local accounts retain their open drafts; missing detail routes offer Sync & review, including a safe device-only state. Eight reference widget checks include 320px/200% text. The regenerated server engine, eight PostgreSQL groups and four Deno HTTP groups pass again; no hosted rollout occurred.

### Noncash write-off and future bill categories

The approved-scope cross-check found two domain operations without a connected user/command path. Partial/full noncash write-offs now work from person debts and bills, with required reason/date, clear receivable/payable review, unchanged cash/spending, retained reversible history, currency/revision validation and stale-draft recovery. Bills closed with a waiver are not labelled Paid. Future payment-category changes are available from bills, check the displayed obligation revision and preserve past payment categories.

Fourteen new normal tests cover exact financial effects, lost-response deduplication, other-device pull, backup/restore/reversal, concurrent offline write-offs, invalid dates/reasons/amounts, changed-debt draft recovery, future category history and concurrent payment rejection. Portrait/landscape write-off tasks run at 200% text. The shared JavaScript engine was regenerated and its PostgreSQL/HTTP groups pass again. Hosted/native acceptance and independent recovery remain open.

### Engineering workflow

[ADR 0001](../architecture/adr/0001-shared-command-engine.md) records the shared command engine and module/storage boundaries. Eighteen duplicated controller rule builders were removed; UI conflict review uses typed DTOs rather than direct SQL. [Contributor instructions](../../CONTRIBUTING.md), a PR template and pinned CI cover analysis/tests, generated-engine provenance, PostgreSQL, Deno HTTP and Android compilation. Ordinary CI requires no production signing secrets; universal release compilation/inspection uses an ephemeral check key and publishes no APK. Review source through a draft PR; do not merge/publish from a green desktop test alone.

### Recovery operations implementation

The independent operations package now owns pinned PostgreSQL/S3 dependencies. A repeatable-read snapshot is compressed and independently AES-GCM encrypted, conditionally uploaded to a private archive key, downloaded/authenticated, retention-checked and advertised through an authenticated latest marker. Worker retries and an independent health command use captured-data age: warning at 45 minutes and failure beyond 60. A 29-day-from-capture sweep verifies deletion; versioned/suspended buckets fail closed. Older v1 archives remain readable. A conditional generation registry outside database snapshots prevents reusing device restore epochs after repeated restores.

**Twenty-seven operations tests pass**, including the actual S3 SDK against synthetic local HTTP for signing, conditional writes and paginated cleanup. PostgreSQL groups pass with occupied-target, missing/stale epoch, future/stale checkpoint, unmapped-identity rollback, tamper and wrong-key controls. These are local contracts, not hosted recovery evidence. The [operator runbook](../../supabase/operations/README.md) documents the protected configuration, independent monitoring and current limits. No runtime, bucket, alert recipient, hosted journal or identity recovery has been provisioned. Compression after querying does not remove database egress; representative workload/quota measurements remain required.

The independent deletion journal stores only encrypted minimal owner/revocation/deadline records under opaque keys. Its authenticated project marker makes wrong/missing key or destination configuration fail closed; records are not negative-cached. The Edge handler journals and verifies deletion before service-only SQL finalization; previous client-callable read/deletion RPCs are revoked. The worker reconciles journal entries before each checkpoint, including interrupted finalization without a connected device. Local HTTP contracts cover journal outages, failed writes, missing/corrupt identity marker and database rollback with a restored fresh session.

A verified owner-bound deleted response now clears connected-device finance, profile/photos, outbox and reminders; private routes unmount to a short Account deleted state. Ordinary session expiry and mismatched deletion responses preserve records. Cleanup retries OS cancellation failures, tombstoned vaults cannot reopen and old portable backups cannot revive them. [Journal checkpoint evidence](../feasibility/deletion-journal-checkpoint.json) distinguishes these local checks from hosted/native proof.

Changed-owner recovery now captures compact owner cursor/epoch/receipt-count metadata in one repeatable-read transaction and fetches complete states/receipts only for changed or seven-day-old copies. Authenticated manifests reference immutable encrypted owner components; source rollback/disappearance, missing/replaced components, partial publication and stale epochs fail closed. Full verification composes the original snapshot for exact restore. A controlled refresh repairs lost components without resetting history or reviving deleted data. Legacy full archives remain readable. Delayed recovery validates RPO at the verified incident while live health and current revocation freshness remain strict.

The updated [pilot assessment](../feasibility/pilot-capacity.md) measures backup download projection of roughly **0.084 / 1.056 / 4.38 GB per 30 days** for light/established/photo-heavy fixtures, versus **3.2 / 46.2 / 193.7 GB** for repeated full captures. This is a fixed synthetic workload, not a hosted capacity pass. The heavy fixture's ordinary sync still exceeds the allowance. [Source-bound recovery evidence](../feasibility/changed-owner-recovery-checkpoint.json) records 27 operations tests and 10 PostgreSQL groups, including concurrent-write consistency and exact composition/restore with independent deletion/fresh epoch. [ADR 0003](../architecture/adr/0003-changed-owner-recovery.md) and the operator runbook explain rollout and incident-time controls. No resources/billing or provider flags were enabled.

GitHub CI [46881723176](https://github.com/maijamalhoon/Hisaab/actions/runs/46881723176) passed all 156 Flutter tests, 14 operations tests, eight PostgreSQL groups, Deno typecheck/four HTTP groups and the universal Android release check at code commit `577da53`. The Android key was ephemeral; no APK was published.

Final native task feedback and performance/accessibility proof remain open. Hosted provider and physical gates are intentionally later in the owner's requested sequence. The complete product is not production-ready.

## First usable checkpoint

### Historical source: account access, database, reminders and portable backups (0.1.3 testing checkpoint)

The owner authorized the supplied Supabase project and USB Redmi 13 testing, then explicitly deferred email/Google provider settings while requesting the screens/database and other app work. The account entry/8-digit auto-submit screens, protected token/PKCE storage, independent per-user encrypted local vaults, stale-open cancellation and route removal on identity switch are implemented. The device-alpha/demo remains explicitly separate; it is not silently imported into a signed-in account. Email sending is gated off in the preview build because sender setup is incomplete; Google is disabled in the project. No hosted sign-in success is claimed.

The real Supabase project now contains **13 RLS-enforced application tables**. Three migration files match the actual hosted history. Verified live grants deny direct money mutation and unfinished command RPC execution to clients. Thirteen local PostgreSQL contract/role checks pass, including the six previously reproduced failures, allocation rejection/review, retry identity, profile isolation and missing/revoked/expired-session denial. Hosted advisor security/health checks completed without warnings; the new relation indexes have informational unused-index notices on the empty database. Complete command mapping, canonical sync projection/rebase, authenticated transport, recovery and deletion operations remain unfinished; this is a protected database foundation, not working multi-device sync.

Home has an interactive monthly spending visual from exact recorded personal costs/paid bills/refunds, with principal/transfers excluded. Empty/single-category states avoid invented comparisons; Hide amounts removes sensitive chart geometry. Optional payment reminders now have encrypted local intent, generic default notification text, optional details/sound, time selection/rescheduling, payment-driven cancellation and recovery after scheduling failure. Notification failure does not undo a saved financial movement. Native reminders use inexact scheduling and request notification permission at the user action; Xiaomi battery controls can delay delivery. Budget alerts and notification action-button snooze are not yet connected.

Portable backup/export is connected through settings and an empty-space restore action on first use. A `.hisaab` file uses standard AES-256-GCM with a random 256-bit recovery key, fresh nonce and authenticated format context. Encryption/decryption run off the UI thread. The key is displayed for explicit safe keeping before saving; it is never embedded in the file. Readable HTML export requires an unencrypted-data confirmation and escapes all user text while retaining exact decimal amounts. [Native picker support/API](https://pub.dev/packages/file_picker).

Restore previews counts/currency and requires matching ownership/schema plus an empty financial space. It detects original operation IDs, validates pending-operation hashes and financial references, and rolls back failed imports, including failures after table replacement starts. Original history and operation IDs are preserved, photos are excluded and restored reminders remain disabled. Occupied spaces are never silently overwritten or merged. A failed import now scrolls its error into view. These manual backups do **not** establish automated cloud backup or the agreed one-hour service recovery target.

The latest full desktop run passed **77 tests**, and static analysis is clean. Added cases cover an independent Node AES-GCM fixture, wrong keys/tampering/PIN rejection, exact amounts above JavaScript's safe integer range, ownership/duplicates, transaction rollback, readable-export escaping and actual restore-screen preview/confirmation. Eight actual widget renders are in `docs/assets/account-reminders/`; they include light/dark backup and 320px/200% text. On physical Redmi 13 model 2404ARN45A / Android 16 / API 36 / ARM64, the earlier native encrypted-storage/loan/receipt/reopen/wrong-key scenario independently passed. The latest reminder test did not complete: its first streamed installation failed; non-streaming retry installed successfully, but the test was later stopped to prioritize the normal test APK requested by the owner. No native notification delivery, native document-picker round trip or biometric result is claimed. The normal 0.1.3+4 ARM64 test APK now builds successfully, verifies against the same Review development certificate, installs in place without clearing data and launches on Redmi 13 with Android activity status `ok`. A copy is in the phone Downloads folder. Its normal main entrypoint/auth/backup classes and absence of the native-test marker were checked inside the APK. The debug activity cold-launch measurement (6,816 ms) is not a production performance benchmark. [Artifact checksum and source fingerprints](../feasibility/account-reminders-backup-checkpoint.json).

The complete UI/UX, broader editing/archive, refunds/reimbursements, app PIN/biometrics, authenticated sync, recovery/deletion and remaining product scope still need work. Provider settings remain deferred as requested. The owner now prioritizes a prompt Redmi 13 test build and focused checks with minimal interruptions/usage.

GitHub source checkpoint `38ad351` contains this implementation. GitHub Actions independently passed analysis and the normal tests on Ubuntu with Flutter 3.50.1; native phone/hosted limitations remain unchanged. The automated workflow pins third-party action commits and uses read-only repository permissions. Main-branch protection requires `analyze-and-test` and disallows force-push/deletion; administrators retain bypass for owner recovery. Private vulnerability reporting is enabled. Development APKs/checksums belong in the clearly labelled 0.1.3 testing prerelease, not Git source. Signing keys, private configuration and financial databases remain excluded.

### Requirements gap check against 0.1.3

Checked the current source against the approved scope and installed checkpoint; all 34 recorded source fingerprints still match. Reused the recorded 77-test run rather than repeating it for this read-only comparison. Connected local workflows, domain-only capabilities and physical/hosted verification must stay distinct.

| Area | Present | Required completion or proof |
| --- | --- | --- |
| Everyday finance | Account types, income/expense/transfers, loans, partial/full settlements, allocation/excess review, bills, opening debts, corrections and investment values | Refund and recoverable-expense/reimbursement user flows; safe transaction editing/recategorization with retained history |
| People and categories | Standalone/inline people, optional relationships, search/filters, generated people avatars, separate payable/receivable totals, custom category creation | Person/account/category editing and archive interfaces; avatar customization and photo selection/removal |
| Home and budgets | Recorded totals, due items, holdings/spending charts, monthly limits/history/overruns, no rollover | More useful period-based insights from real data; optional 80%/100% notifications; preserve refund/category rules through the complete interface |
| Account and profile | Email/code screens, complete-code submission, protected session/PKCE storage, per-user local vault separation and conditional sign-out | Real OTP delivery, expiry/replay/autofill and Google flows; profile/avatar/photo management and verified recovery. Provider settings explicitly deferred by owner |
| Device access | Platform-protected random database keys and encrypted SQLite | Connected four/six-digit app PIN, supported OS biometrics, background/restart locking, retry/recovery/key lifecycle and private app-switcher behavior |
| Synchronization | Atomic local ledger/outbox, retry guards, protected Supabase schema/session/RLS foundation | Complete server command coverage, authenticated transport, incoming projection/rebase, bootstrap, reconnect/retry, visible record states and conflict resolution; prove two devices preserve independent/stale operations |
| Reminders | Durable optional local intent, privacy/sound controls, reschedule, cancellation after settlement | Redmi notification permission/delivery/reboot/tap checks, notification snooze actions and budget threshold alerts; unlocked destination handling depends on completing app lock |
| Backup and ownership | Manual AES-GCM backup, preview, exact restore into an empty matching space, duplicate checks and readable HTML export | Native picker/new-device round trip, prototype/old-install migration, automated independent service recovery within one hour, verified identity recovery and immediate revocation/30-day deletion including backups |
| UI/UX and accessibility | Purple identity, typography, light/dark/system themes, charts, optional haptics, some reduced-motion behavior and selected 200% text tests | Consistent complete flows, more purposeful visual/motion states and less repetitive copy; full TalkBack/contrast/touch/keyboard/reduced-motion and real-device task validation |
| Delivery and operation | Development APK installed/launched on Redmi 13; repository remains MIT | Production signing and safe upgrade/migration, release-mode size/startup/memory checks, lower-end evidence, zero-cost 50-user capacity/restore validation, and verification of the Vercel download/privacy/source experience. No current public landing deployment was independently checked in this comparison |

Retain the existing Flutter/Drift/Supabase work. Complete and test the financial-command/sync contract alongside missing local workflows rather than leaving synchronization until the end; provider dashboard settings can stay deferred. Continue visual refinement on actual connected flows. Native access, recovery/deletion and release/operational proof remain necessary before expanding real-user reliance. Bank linking, payment execution, groups, recurring automation, live feeds, advanced forecasting and store distribution remain outside the approved first release.

### Current working tree: local finance expansion (0.1.2, unreleased)

Money now opens **Bills** (one-time bill creation, partial/full payments and retained bill histories) and **Budgets** (month navigation, recorded category spending, month-only or repeating limits, overspending and custom category creation). Home shows current configured budget progress and opens bills from due items. Person details offer **Add existing debt**, and new loan forms accept optional due dates. Account details offer **Update value** for investments and explained **Correct balance** for other accounts; transfers/contributions remain separate. These are connected local encrypted-database/outbox commands, not sample-only screens.

All **61 normal tests passed** on the current Windows toolchain, including exact monthly bill recognition/reopen/idempotency/reversal, due-date save/review, both debt directions, 200% text bill/payment/budget/valuation/correction flows and the earlier financial scenarios. The seven W probes now all pass; R01–R06/R09 are covered by normal regression tests. R07/R08 are promoted to `app/test/sync_guard_test.dart`: rejected/unknown acknowledgments retain pending intent, and unapplied changes or a changed restoration epoch cannot advance the local cursor. Incoming canonical projection/rebase is explicitly unimplemented; these guards do not make sync usable. Budget/category and allocation-dialog field lifetimes and large-text dropdown overflows were repaired during verification. Static analysis is clean. Eight [rendered screens](../assets/local-finance/budgets.png) are actual widget captures; they do not establish native-phone performance.

Appearance now offers saved Device theme / Light / Dark choices. The actual app changes immediately, follows device brightness in automatic mode, and keeps fictional demo preferences separate. The preference survives encrypted database reopen without creating ledger/outbox records.

The source version is **0.1.2+3**. The local development APK `artifacts/Hisaab-Review-0.1.2-debug.apk` now builds successfully; its manifest and v2 signature verify. It is 177,803,603 bytes, minSdk 24/targetSdk 36, with ARMv7, ARM64 and x86_64. The public download remains 0.1.1; the new artifact has not been published. [Version-specific evidence and SHA-256](../feasibility/local-finance-checkpoint.json).

A build made with `HISAAB_REVIEW_BUILD=true` uses `app.hisaab.hisaab.alpha.review` / **Hisaab Review**, independently from the previous alpha and its records. The uppercase flag works across Windows and other hosts without environment-name case conversion. Its development certificate differs from the historical alpha's, so it is not a signed upgrade. Never uninstall the old app to force an update; no migration or portable recovery route is complete yet.

After receiving this APK and the manual checklist, the owner reported **“all working” on Redmi 13**. Record this as an owner-reported smoke walkthrough of the supplied build, including the checklist's financial/UI/reopen tasks, not independently observed per-step results. Exact OS/variant, performance timings, formal accessibility, native security and upgrade/recovery behaviour remain unmeasured. No USB/instrumented device run was performed.

Still unfinished locally: readable export and protected restorable backup/import, broader editing/archive, refunds/reimbursement UI, category rename/archive and budget notification preferences, profile controls, native lock, notifications and further task-based design/accessibility work. Supabase live identity/sync/recovery/deletion and Vercel publication remain deferred. Nothing here makes the complete product production-ready.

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
| Local correctness | 26 desktop tests pass for 0.1.1; analyzer clean. Earlier 0.1.0 native Android 8.1/API-27 x86_64 encrypted loan/repayment/reopen scenario passed |
| Distribution | Development APKs and source distributed through GitHub prereleases; no hosted service or store publication |

The welcome and settings state that this alpha saves on the device and cloud sign-in/backup are not connected. Demo records use a separate memory database, never enter the personal vault, and disappear on exit. No pretend successful authentication, cloud backup or synchronization is shown.

The application does not use the pre-existing custom crypto vault_service.dart or incomplete sync scaffold in this checkpoint. Those require dedicated review/replacement/integration before their features can be enabled. An unused file is not a validated security feature.

## Current build and evidence

- [Install and test guide](alpha-testing.md).
- [Original 0.1.0 build evidence and source fingerprints](../feasibility/alpha-build-evidence.json); [0.1.1 usability build evidence](../feasibility/alpha-0.1.1-build-evidence.json). Evidence is version-specific; preserve earlier results rather than replacing their hashes with new source.
- The universal development APK includes ARMv7, ARM64 and x86_64: approximately 222 MB for 0.1.0 and 178 MB for 0.1.1. These sizes/performance are not production release measurements. It is development-signed under the separate .alpha application ID; production signing remains unconfigured. The 0.1.1 package has version code 2, the same application ID and certificate as 0.1.0, and no database-schema/key-identifier change. Physical upgrade retention is still untested.
- The continuation chat independently ran the native scenario on Android 8.1/API 27, confirming platform-protected storage round-trip, encrypted reopen, expected linked balances/outbox and wrong-key rejection. The previous owner also recorded an API-36 run. Neither is a physical Redmi 6/MIUI or hardware-backed biometric test.
- Two active chats were found sharing this checkout. The user selected the continuation chat; the original owner confirmed it stopped. Shared completed work and source changes are preserved. No further parallel edits/builds should be started in the original chat.
- The original Hisaab.html hash remains unchanged. Completed PostgreSQL and software-vault experiments were reused.
- Final APK verification: Android development signature verifies, installation succeeds on API 27, and the normal application's welcome screen renders. [Native screenshot](../assets/alpha-ui/android-api27-welcome.png). The debug launch initially exceeded Android's synchronous wait window before rendering; no startup benchmark is claimed. Physical Redmi 6 testing remains pending.

## Continue toward the complete agreed alpha

### First usability iteration: 0.1.1

The owner installed 0.1.0 on a **Samsung S22** and reported that records survived closing and reopening the application. They also found the flow complicated and the UI/UX unfinished. Treat this as useful physical-device feedback, not a security, performance or comprehensive persistence test. Redmi 6 validation is still pending.

The first refinement removes the generic Record money menu and transaction-type dropdown. The + action opens grouped Spent / Earned / Moved and lending/borrowing/payment choices directly, followed by the relevant form. First-account creation returns to that chosen intent. Account/person creation remains available in the chooser.

Short destination fades, action press feedback and save progress make state changes visible. Touch feedback is optional and saved locally. Motion respects the device's reduced-animation setting. Amounts remain exact and change only after a completed financial write; animation does not invent intermediate balances.

This is a focused usability improvement, not completion of the visual design. Further work includes task-based review of first use, people/debt discovery, allocation comprehension, account creation and correction paths; stronger visual hierarchy and distinctive, purposeful motion should be judged through those real workflows. Preserve the complete approved scope while iterating. Do not add a fresh planning/approval cycle for routine refinements.

1. Finish this vertical flow, native build, screen review, restart and accessibility checks. Provide a clearly labelled personal alpha build and installation instructions.
2. Add the remaining local workflows: one-time bills, budgets/category settings/refunds, manual investment values, opening obligations, editing/archive/search, reminders, insights, export/restore and migration review. Preserve every agreed financial rule.
3. Complete identity, native app lock/key lifecycle, server validation/isolation, real multi-device synchronization, conflict UI and account recovery/deletion. Existing scaffold is reviewed evidence to build on, not a claim that these work.
4. Prove free-service OTP delivery/capacity, independent hourly recovery and deletion-safe restore; run the approved personal/task-based pilot. Expand direct installation only with the appropriate evidence.
5. Validate iOS on the required macOS/physical hardware before its later public release. Store publication is deferred.

Zero initial spending, up to 50 initial pilot users, private records, future Android/iOS readiness and repository-only documentation remain unchanged. No external deployment, paid signup or store publishing is authorized by this checkpoint.

## Acceptance and reporting

### Unreleased trust fixes — 2026-12-01

Transfer review now explicitly shows From/To accounts and the effective date before confirmation. Two new widget scenarios cover ordinary and 200% text, editing without posting, one confirmed transfer, exact persisted balances and unchanged net worth. Both pass, alongside the two inline-person scenarios. This is a focused improvement to the working flow; export/restore and the broader Home/People/entry design remain next work.

Repaired R01/R02/R09: reversing consumed funds cannot create a negative non-bank balance; cancelled payments/write-offs no longer permanently block correcting their original loan; inline person creation returns and selects the exact saved person, while cancellation retains the existing choice and draft. The selected person is verified through review, final save and reloaded database records.

All **35 normal test cases are verified**: the full run passed 33 and exposed a nullable-key mismatch in two new test finders; those test-only finders were corrected and both widget cases passed on rerun. Static analysis is clean. Reversal coverage includes both debt directions, active dependency protection, bank overdrafts, consumed transfer destinations and failed-write/outbox preservation. R01/R02/R09 are promoted to normal tests; six unresolved R03–R08 audit cases remain separate. Historical audit failure artifacts are retained. No schema/dependency change or native phone result is claimed.

The current initial pilot is **50 users at zero cost**, with later funded capacity as usage grows. UI/UX refinement continues through real Home, People and recording tasks alongside the remaining product work. See [pilot plan](pilot-plan.md) and [decisions](../decisions.md).

The [2026-12-01 repository review](repository-review-2026-12-01.md) consolidates the earlier branch audit with independent Windows verification of reversal, domain and inactive backend/sync defects. Existing passing fixtures do not establish coverage of those edge cases. Repair the reproduced financial blockers before relying on the affected flows; keep hosted scaffolds disconnected until their contract/security/sync checks pass.

Use [acceptance criteria](../product/acceptance.md) and the [feasibility evidence index](../feasibility/README.md). Record exact commands, test counts, device/build mode and limitations. Desktop success does not establish Redmi 6 performance, native key protection or disaster recovery.
# Database preimage checkpoint — 2026-12-03

Owner database verification now passes and its operator credential is protected
outside Git. Authenticated encrypted PostgreSQL snapshot/readback and an isolated
local restore match all table content digests and Hisaab definitions/grants.
The exact two pending migrations apply locally, deny client financial access and
roll back to the original inventory. The explicit atomic rollout additionally
rejects stale/changed preimages and reconciles lost commit acknowledgements.
All 90 operations groups and four additional real-PostgreSQL rollout groups pass;
the previous TLS checkpoint passed CI run 47093497443. Current changes require
their own CI. Hosted migration/Edge activation, independent recovery escrow,
local/hosted retention and physical-device/pilot acceptance remain open.
See [observations](hosted-recovery-2026-12-03.md) and
[rollback runbook](database-rollout-runbook.md). Two failed rehearsal folders
remain protected after automatic review rejected their cleanup; do not count
all-copy cleanup as complete.

## Hosted backend checkpoint — 2026-12-03

Canonical/journal migrations are now deployed atomically with their verified
encrypted preimage. All five history entries, 15 forced-RLS tables, client denial,
server grants and unchanged existing Auth data passed live checks. finance-sync
version 1 is ACTIVE with JWT verification on, scoped D1 journal settings verified
by provider digests, and anonymous/invalid-token HTTP 401s. Valid-owner/native
sync remains untested. Checkpoint 103842f passed complete CI run 47099773572;
7862c3a also passed run 47098117839.

A sixth, **unapplied** migration now prepares a separate NOLOGIN/NOBYPASSRLS
archive worker with only three table SELECT policies and narrow finalization.
The job rejects postgres/operator principals. Five real-PostgreSQL rollout/role
groups and six job groups pass; the complete existing 11 canonical contracts
also pass. The protected owner-note helper validates independent recovery keys,
refuses redirected reveal and preserves key material on retry/corruption in a
real Windows DPAPI test. The owner chose a password-manager secure note; the
independent-save/readback receipt is still required. Production capture, alerts,
hosted restore/retention and native/pilot acceptance remain open. Four failed
local rehearsal directories are preserved; two were in the rejected cleanup
attempt. No merge, release, signed upgrade or one-hour RPO is claimed.

## Restricted archive role hosted — 2026-12-03

A fresh five-entry encrypted preimage passed isolated restore and role rollback.
The archive access migration is now applied: hosted history has six entries,
with NOLOGIN/NOBYPASSRLS and live verification of recovery-only reads, Auth and
financial-write denial, and API-role isolation. Client financial access remains
denied; no runtime password or scheduled capture is configured. The deployed
role source passed full CI run 47101092396 at dcdbc1f. The new staged helper
extension and orderly temporary-cluster shutdown need their follow-up CI.
Owner secure-note hidden readback remains pending. Six earlier failed private
rehearsal directories remain preserved; all-copy cleanup/retention is unproved.

## Device-only account migration — 2026-12-03

The app now offers a separate Device records review after sign-in and from
settings. It proves that original operation history reproduces exact balances,
shows counts and dates, requires explicit acceptance, and preserves the original
encrypted copy. A durable owner/batch claim makes that copy read-only and blocks
other accounts or signed-out use. Source/target protection, changed local intent,
background interruption, late identity changes and verified deletion have
explicit guards. Lost acknowledgements retry the same batch and operation IDs.

The shared compiled engine validates intermediate int64 values. A new service-
only SQL batch commits the empty target and all receipts atomically; portable
backup owner checks remain unchanged. Four real PostgreSQL migration contract
groups, the existing 11 canonical and five Deno HTTP groups pass. Thirteen
focused Flutter migration tests and eight auth tests pass. The staged rollout
helper now recognizes the exact six-entry baseline, preserves the restricted
archive role through rehearsal/rollback and checks migration RPC denial.
Six real PostgreSQL rollout groups and four encrypted-checkpoint unit groups
pass. The prior recovery-note checkpoint 25c19ea passed full CI run 47106770337.

The complete renderer passed 54 screen/dialog states in six viewport/text
configurations (324 states), including the new migration review. Changed
migration screens were visually inspected; earlier unchanged-screen visual
review is retained. The fresh six-entry encrypted preimage, isolated restore,
access checks and migration rollback passed with unchanged two Auth users and
zero sessions/financial rows. [Evidence](../feasibility/device-migration-checkpoint.json).

This seventh migration and updated Edge bundle are not yet deployed at this
source checkpoint. Full CI, hosted valid-owner migration,
native interrupted upgrade and real-device acceptance remain separate gates.
Independent owner-note readback and backup runtime activation remain pending;
no billing, runtime archive password, release or merge was enabled.

The migration source checkpoint a8963b4 passed all three CI jobs in run
47117924415, including 194 Flutter tests and universal Android release
verification. A subsequent sync isolation review binds each production
transport to its vault UUID, explicitly captures that account's bearer token,
rechecks identity after refresh and HTTP completion, and requires owner-bound
success responses. Canonical replay also rejects a response naming another
owner before accepting an outbox item or projection. Four new isolation tests,
the four fresh-identity tests and nine protected-vault recovery tests pass;
the five real Deno HTTP groups pass with owner-bound replies. This is source
evidence, not physical or hosted valid-owner financial acceptance.

## Device migration backend hosted — 2026-12-03

The seventh migration is now applied using the fresh encrypted six-entry
preimage and verified isolated rollback. Live checks retain 15 forced-RLS
tables, service-only migration access and the restricted NOLOGIN archive role;
existing Auth users/sessions and empty financial data are unchanged.
Owner-bound Edge source 99736a2 passed complete CI run 47119381551 and is now
ACTIVE as finance-sync version 3 with JWT verification on and scoped journal
secret digests verified. Anonymous and invalid-token probes return 401.
[Hosted evidence](../feasibility/hosted-device-migration-2026-12-03.json).

The protected Edge deployment helper keeps existing control keys in private
child environment references, checks target/function/JWT state after deployment
and emits only metadata. A success-status allowlist omission in its PowerShell
wrapper initially reported failure after the remote deployment; direct remote
inspection confirmed version 3 and the wrapper now recognizes that status.
No financial runtime, app readiness, billing, valid-owner/native acceptance or
independent key escrow is claimed. Versioned sync/photo transport remains a
separate in-progress source change.

## Versioned sync and admission — 2026-12-03

Source now separates the canonical wire base from pending local state, sends
bounded changed rows and caches private photo versions inside encrypted SQLite.
The financial projection and all backup formats retain complete inline photos.
Masked server computation plus atomic photo reattachment avoids repeated image
downloads on ordinary money commands. Full reconciliation, original operation
receipts, exact int64 values, restoration epochs and owner deletion remain
required. History forks stop pending uploads and provide a backup route.

Identity alone cannot activate cloud money: the server defaults closed behind
a valid explicit pilot UUID list and separate readiness/10-or-50 limit settings.
The app similarly permits viewing the original while financial migration is
disabled. Migration review identifies the selected account and a pending move
keeps its original read-only for safe retry.

Eight client cache tests, a pending-status widget check, 14 migration tests and five transport identity tests
pass. Five PostgreSQL wire groups include 300 collection transformations; seven
rollout groups, 92 recovery operations tests, 11 canonical PostgreSQL groups and
seven Deno HTTP groups pass. In a declared synthetic one-owner fixture, JSON
bytes are 116,880 for a complete legacy pull, 1,120 for photo-masked computation,
1,135 for one delta and 148 for an unchanged head. A shared 57,882-byte photo
version is downloaded once; this is not a 50-user/hosted/phone capacity claim.
[Measurements](../feasibility/versioned-wire-results.json).

A fresh seven-entry encrypted preimage captured 14:26:38Z passed exact restored
inventory, new trigger/access checks and rollback of the pending eighth
migration. It preserved two Auth users, zero sessions and zero financial rows.
Full CI, hosted transport/admission deployment and native/capacity acceptance
remain pending at this source checkpoint. The protected Edge/rehearsal source
checkpoint 003b9aa passed complete CI run 47122411815. Owner independent-note
readback, scheduled recovery, independent monitoring, retention/restore drills
and physical/pilot tests are still open; no release or billing is enabled.

Local saves now mark pending status immediately after durable commit, rather
than waiting for the next network run. Indexed aggregate counts avoid reading
accepted command/photo payloads; the maintenance index leaves schema version,
financial columns and vault keys unchanged. Pending/error states cannot say
Up to date or All clear. The changed review/admission/migration states extend
the renderer to 58 states, with focused 200% portrait/landscape rerenders in
addition to the earlier complete six-configuration matrix.
[Exact follow-up checks and source fingerprints](../feasibility/versioned-sync-ui-checkpoint.json).

## Versioned transport hosted and independent monitor source — 2026-12-03

Complete CI 47137555884 passed all three required jobs for ec36dfe, including
Flutter tests/analysis, PostgreSQL/HTTP contracts and universal Android release
verification. A new encrypted seven-entry preimage captured 15:28:40Z passed
isolated restore, exact inventory/grant/trigger comparison and rollback. The
eighth migration is applied, with 16 forced-RLS tables, service-only wire RPCs,
enabled derived-cache triggers and owner-deletion cascade. Existing two Auth
users, zero sessions and zero financial rows are unchanged. Edge version 5 is
ACTIVE with JWT verification; anonymous/invalid-token probes return 401.
[Hosted evidence](../feasibility/hosted-versioned-sync-2026-12-03.json).
Financial admission remains closed; no native valid-owner acceptance is claimed.

The final 58-state screen inventory now passes all six viewport/text settings
(348 render checks), including the four new migration/sync states. These are
synthetic renderer checks, not TalkBack, keyboard/system picker, phone latency
or physical Android acceptance.

Independent monitor source now authenticates a small encrypted, head-bound
freshness report without possessing the financial archive key. Five-minute
ticks, 45/60-minute ages, real weekly full verification, failed/deduplicated
alerts and stale-monitor detection have local SQL/crypto/runtime coverage.
[ADR 0008](../architecture/adr/0008-independent-recovery-health.md).
Cron/capture remain disabled; owner note readback, actual alert destination,
hosted CPU/quota/trigger tests, restore/retention and physical/pilot gates remain
open. A staged derived key is not owner escrow or a healthy backup.

## Owner QA artifact and protected landing — 2026-12-03

Monitor checkpoint 39aef2c passed all required CI jobs in run 47142321494.
Cloudflare Worker version 233dd84f-a300-4840-b666-d649e01a94ec is deployed with
the additive health schema and derived health-only secret. Primary readback
shows zero health/monitor rows, zero financial heads, one existing journal and
zero revocations. Four-role encrypted-reference/CAS/cleanup regression checks
still pass. Monitoring's enable flag is false and Cron configuration is empty.
This is staging, not an operational backup/monitor or RPO pass.

The original production signing material was located in its existing protected
folder, without printing or regenerating it. The older signed 0.2 baseline is
preserved. A current owner-only QA APK builds and verifies at 69,072,073 bytes,
SHA-256 `fc24d2fe704e99d6f5662e7687712e6decdfb0b6c45e9fe5037b04b3396aba59`,
with the original certificate and all three complete release ABIs. Email and
Google controls are enabled only in this local QA artifact for native testing;
financial sync remains disabled. It is neither installed nor uploaded/released.
[Artifact evidence](../feasibility/owner-qa-apk-2026-12-03.json).

Release inspection corrected the handoff: 0.1.3 is a draft containing a checksum
file but no APK. Actual public prerelease is 0.1.1. Its downloaded bytes match the
provider/checksum file, manifest and development signature. Alpha, Review and
production have different package/certificate identities; do not infer an
in-place update between them or uninstall an original to bypass a mismatch.

The new static landing has privacy/support pages and an explicitly historical
download card. It is staged behind All Deployments Vercel Authentication, with
domain promotion skipped; anonymous requests redirect to login. Authenticated
page/content/header and external-link checks pass. Documented browser access
timed out, so website visual/keyboard acceptance remains open. No private test
mailbox is published as support. [Staging observations](../feasibility/owner-independent-staging-2026-12-03.json).

The revised local 50-owner model includes real wire/asset/compute RPCs, extra
unchanged polls, wire-state storage and weekly full verification. Heavy-case
backup plus versioned PostgreSQL reads still total roughly 5.734 GB/month before
other overhead; it is not safe-Free or hosted capacity evidence. Current primary
Backblaze pricing lists A/B/C transactions as free; verify the existing caps'
actual behavior rather than treating older B/C prices as current. No limits were
relaxed and Event Notifications remain off.
[Measurements and assumptions](../feasibility/versioned-pilot-capacity-results.json).

The [owner resume guide](owner-resume-2026-12-03.md) preserves the remaining order:
saved-note readback and alert/support ownership, live recovery/retention/capacity,
then real native sessions/financial journeys, signed upgrade and tester study.
No merge, public launch, billing activation or completed physical gate is claimed.

## Capture shipping-boundary follow-up — 2026-12-03

Before updating the inactive capture Preview, inspection found that its root
shipping filter excluded the newly shared `recovery/control/health.mjs`. A normal
full-checkout bundle had not caught the missing provider input. The actual build
now validates every bundled dependency, build/package inputs and pinned CA
against `.vercelignore`; the crypto module is explicitly included while control
Worker/operator/secret helpers remain excluded. The old filter reproduced a
build failure before the fix. Eight job groups now include a real filtered
bundle, deliberate excluded-dependency failure and private-file/operator boundary
checks. The official CLI dry-run also contains the required module/guard/CA and
excludes user data and unrelated apps. No financial callback was invoked.

## Owner escrow and private alert delivery — 2026-12-04

Owner hidden recovery-note readback passed against the existing project,
registry and saved-note digest. No master key was replaced. This closes the
saved-note verification step, not physical disaster restore/signing custody.

Shipping fix 5918b10 passed all three CI jobs in run 47161024075. The filtered
Node 24 recovery Preview dpl_FRqhbQEeUyopjg5VmrScrqdmviba is READY. Its private
schedule callback has no public URL (authenticated ordinary HTTP returns 404),
and the single 15-minute schedule remains inactive. No capture was invoked.

The separate protected Brevo SMTP credential passed local DPAPI/identity/TLS
checks. Source now supports pinned implicit-TLS email alerts with bounded SMTP
parsing, fail-closed timeout/authentication, key/destination-bound acknowledgements
and preserved monitor leases. An explicit operator-only test sends the actual
status without manufacturing scheduled freshness/readiness. The installer never
forwards archive/control credentials to the relay. Actual hosted email receipt,
CPU/quotas, capture/restore/retention and native/pilot gates remain open.

## Live private alert and current-schema rollback copy — 2026-12-04

Health email source 38494c3 passed all three required CI jobs in run 47277889925.
The correct control Worker is deployed with the SMTP route, monitor flag false
and no Cron. Its explicit operator test submitted the real `unavailable` status
to Brevo, and the owner confirmed Gmail Inbox receipt. Temporary sender rewriting
was observed. The test writes no scheduled freshness/readiness; live health still
reports unavailable/unready. No financial head or automatic capture exists yet.
[Hosted alert observations](../feasibility/hosted-private-alerts-2026-12-04.json).

Preparing restricted runtime access exposed a checkpoint-tool gap: the current
eight-migration/16-table schema was not accepted as a new rollback-copy baseline.
The tool now accepts exactly that reviewed stage, requires trigger inventory and
returns an empty pending plan. A completed rollout cannot be reapplied. A fresh
448,934-byte encrypted copy captured at 2026-12-04T06:02:22.624Z restored locally
with exact table/catalog/grant/trigger comparison, no pending migration, verified
rollback and confirmed temporary-cluster cleanup. Two Auth users, zero sessions
and no financial rows were preserved. Its SHA-256 is
`6879b7e8a22f079f87d5267dec07faaad8f23d7d5015ca87871ee3b9cff97ff9`.

The restricted-login source uses a pre-persisted random candidate, salted SCRAM,
a maximum 90-day expiry, the existing narrow role and exact current checkpoint.
Real local PostgreSQL tests prove login, wrong-password rejection, denied Auth
reads/financial writes, resumed setup without rotation and expiry mismatch
rejection. Operator-only preparation modules are excluded from capture shipping.
This has NOT enabled the hosted role or created a runtime credential. The local
Windows owner bridge returned Access Denied and subsequently was absent; the
cause is unconfirmed. No protection was disabled, missing file recreated or
alternate credential path executed. Resolve that local security/file event
before the protected hosted provision step.

Supported Chrome access now works. Protected landing home/privacy/support DOM
navigation, 320px horizontal bounds, visible home/checksum focus, keyboard
checksum disclosure and support skip-navigation were observed. Home desktop and
phone/privacy phone screenshots were inspected. Browser capture was intermittent;
remaining page sections, desktop privacy/support, 200% zoom and reduced-motion
visual checks are still open. The temporary viewport was reset and audit tab closed.

## Confirmed local endpoint-security block — 2026-12-04

The owner supplied the Bitdefender event for the missing Windows operator bridge.
On-access scanning reported a CMD-Heur detection and deleted
`supabase/operations/prepare-archive-database.ps1` at 11:08 Asia/Karachi. This
resolves the earlier unknown file disappearance. The file was an agent-authored
setup helper; its intended purpose does not establish a vendor false positive.
It was not restored/recreated, exclusions were not added and protection remains
unchanged. The proposed bridge gathered protected credentials for a private
operator child process; that local execution path stays blocked pending security
review. Do not use another filename, encoding or launcher to evade detection.
No hosted archive login/password was configured and automatic capture remains off.

Source checkpoint 1443102 passed all three required CI jobs in run 47280736103:
analysis/full app and backend contracts, Windows protected operations, and the
universal Android verification release. This is source evidence, not live
financial recovery, physical/native acceptance or permission to release.

## Owner-managed restricted credential — 2026-12-04

A supported provider-native route was reviewed on the exact Hisaab Roles page.
The owner enabled only the archive worker login and reset/saved its password;
no password was supplied in chat or read by the agent. A preceding guarded
configuration set a 90-day expiry while login was still disabled. Post-owner
readback confirms login enabled, expiry 2027-03-04T06:49:01.338374Z, connection
limit 2 and all elevated powers disabled. Only the three recovery-table reads
remain granted; Auth/session reads and financial writes/commit are denied.
Eight migrations, two Auth users, zero sessions and zero financial spaces/receipts
are unchanged. No blocked helper was restored/recreated or executed.

The private capture accepts a provider-managed password Secret and constructs
its fixed restricted TLS pooler URL in memory. URL metacharacters are encoded
for the actual pg parser; ambiguous dual settings, weak/invalid input and TLS
replacement fail closed. Source and shipping-filtered build tests cover the new
route. Provider Secret entry, actual runtime login, scheduled capture, complete
archive/restore, quota/retention and native/pilot acceptance remain open.

## Scoped runtime staging preparation — 2026-12-04

The owner-entered archive database password is confirmed as a sensitive Vercel
Secret in both Production and Preview on the isolated recovery project. Its
value was not read. Implementation 2d57443 passed required CI in run 47285634517.

A separate scoped runtime installer has synthetic provider/concurrency/privacy
coverage and a real Windows-DPAPI fixture. It requires the owner escrow receipt,
selects only the archive control token, and validates B2 scope/current journal
before staging. DB administrator/checkpoint keys and Edge/monitor/operator tokens
are not sent. Private CLI stdin, pinned project/root/runtime, Secret types,
matching intent reconciliation and disabled capture are enforced. The local
real-material validation passed without contacting any provider or changing
keys. Runtime connection/capture/restore and monitor activation remain pending.

## Staged private runtime configuration verified — 2026-12-04

The first installer completed provider writes but stopped at readback: Vercel
Config metadata exposes ciphertext as `encrypted/config`, not plain text. The
provider-compatible readback uses official in-memory `env run` for a strict public
allowlist. Vercel excludes all six Secrets; no plaintext env file is written.
A resumed run verified all public values in both environments and added zero
variables. The 12 public settings and five backup Secrets are staged alongside
the owner-entered DB password. Capture is false and the single private schedule
remains inactive. No deployment/callback/financial archive was invoked by staging.

Run 47288509494 passed analysis/full app/backend contracts and Android build but
failed the new Windows staging fixture because eager provider imports required pg
on that dependency-free job. Input-only validation now loads no provider modules;
a fresh-checkout fixture proves it without node_modules. Seventeen local job
checks pass, including the native DPAPI fixture, actual shipping boundary and
opaque Config readback model. A new full required CI run is needed for this fix.

## First hosted capture and independent full readback — 2026-12-04

The Windows dependency fix passed every required job in run 47290476951 at
0a180d5. The exact private Preview dpl_Gjj7obAGpmRFk5dr4PwVwaX3nd1r then received
a deployment-only capture enable override. The project-level enable flag remains
false and the single branch/user-scoped schedule remains inactive. One explicit
manual invocation succeeded (schx_22KRZQSCSEMYWKPCEAQ00GX2EX, 10,952 ms).

The resulting checkpoint is 2026-12-04T07:42:15.927Z, expiring at
2027-01-02T07:42:15.927Z. A separate local protected read authenticated/decrypted
the full published archive through exact B2 file references and read the current
independent journal at 07:49:48.332Z. No DB was contacted, no remote state was
written and no decrypted financial file was created by that read. There were
zero owner spaces, receipts and revocations. This proves the empty hosted path,
not nonzero financial recovery, Auth mapping or restoration into a clean target.

The independent health reader observed healthy checkpoint status, with
monitorFresh/alertsReady/ready false because automatic monitoring is not active.
Automatic trigger delivery, actual CPU/traffic/storage, stopped-provider/monitor
alerts and clean restore/retention remain required. Financial admission and
public release remain closed; native and pilot acceptance have not run.

## Bounded scheduled capture and independent monitor — 2026-12-04

The existing private branch/user schedule was enabled for two hours only,
automatically expiring at 09:52:15.133Z. Its first actual scheduled execution
schx_3DRK6PJVPPK6H16SQDWK118GQM succeeded. A separate protected full read authenticated
the new 08:05:31.759Z checkpoint and current journal at 08:08:00.821Z. Ledger
owner/receipt/revocation counts remain zero. Production capture is still disabled.

After the owner escrow, manual Inbox alert and full archive readback prerequisites,
the reviewed Worker was deployed with explicit monitor-enable and five-minute
Cron overrides (version 391c355e-1e57-4809-b743-3c96536047a1). Checked-in defaults
remain disabled. Real-time provider observation captured the first scheduled
event with outcome ok, 7 ms CPU, 863 ms wall time and no exceptions. The live health
reader reports alert acknowledgement; owner receipt of the scheduled message is
still pending. A new capture head correctly requires a new matching monitor tick.
One observed tick is not a sustained CPU/availability or stopped-monitor pass.

D1 provider info reports primary-only reads, 28,672 bytes, 295 rows read and
25 rows written over 24 hours at this initial empty-ledger checkpoint. These are
observations, not a measured ten-user workload. Complete source 0c56a8a passed
all required CI jobs in run 47292957831. Separate desktop visual inspection of
all Support/Privacy sections found no clipping; browser 200% zoom and reduced
motion acceptance remain open. A direct /support request returned 404 because
the static route is /support.html; actual page navigation uses the valid route.

[First hosted capture evidence](../feasibility/hosted-first-capture-2026-12-04.json).

## Owner alert receipt and isolated service restoration — 2026-12-04

The owner confirmed the automatic healthy email reached Gmail Inbox. A protected
non-secret receipt records that attestation. This closes initial scheduled Inbox
delivery only; warning/overdue/recovery, delivery failure and stopped-monitor
acceptance still require their separate checks.

The actual 09:20:31.391Z hosted financial checkpoint and current independent
journal were restored into two newly created loopback-only PostgreSQL targets,
using the verified separate 06:02 identity/schema copy. Independent D1 allocation
issued epochs 2 then 3 for the same checkpoint. Exact projection/receipt/revocation
readback, absent sessions and orderly temporary-cluster removal passed. Existing
keys/copies and the live financial database were preserved. No DB operator
password was read or forwarded. The temporary PG directory holds restored records
under owner-only ACL; encrypted handoff files are removed separately.

Both hosted rehearsals restored zero financial owners and receipts. Nonzero
financial recovery, fresh real-owner UUID mapping, complete provider Auth/settings
recovery and all-copy retention remain open. The new readback verifier separately
passes the real local PostgreSQL contract with 50 active restored owners and
rejects a deliberately changed projection. Twenty-two private-job checks pass,
including three orchestration scope/privacy/cleanup controls. Required CI for
this implementation is pending.

[Isolated service restore evidence](../feasibility/hosted-service-restore-2026-12-04.json).

## Owner UI redesign candidate — 2026-12-04

The owner rejected the previous presentation and requested UI/flow work first.
Version 0.2.1+6 rebuilds the shared visual system, Home/People/Money navigation,
money surfaces, direct person settlement shortcuts, grouped full-page settings,
auth/onboarding presentation and finite reduced-motion-aware feedback. It does
not change the financial engine, database format or identity/vault routing.

The earlier native checks received owner attestations for Gmail OTP, exact
loan/partial receipt/transfer totals, offline restart and reconnect persistence,
PIN lifecycle locking and fingerprint cancel/unlock. Google sign-in using the
same Gmail then opened Home without those test records. Provider evidence showed
the same UUID, email+Google identities and two sessions. Vault continuity and
server logout acknowledgement remain release blockers; neither is claimed fixed
by this visual candidate. No merge/reset/deletion was attempted.

The controlled capture schedule is disabled and the health Worker has no cron
triggers while financial admission remains closed. Existing journal state and
encrypted recovery copies are retained. The warning/overdue drill was cancelled,
not passed. CI run 47309483367 passed the preceding recovery source 4f6d806.

[UI redesign scope and limits](ui-redesign-2026-12-04.md).
