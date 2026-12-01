# Decision register

Updated 2026-12-01. This file records status and supersession; [product scope](product/scope.md) owns detailed normative behaviour.

## Approved product decisions

| Decision | User response / approved result |
| --- | --- |
| New unpaid personal bills | Include simple one-time bills |
| Bill spending recognition | As payments are made |
| Opposite debts with one person | Keep both obligations |
| Transaction input | Manual recording |
| Currency | One currency per user |
| Investments | Manual investment values |
| Savings | Savings accounts and holdings only |
| Offline | View and record transactions; whole-scope review includes editing and retained conflicts |
| Devices | Multiple personal devices |
| Lock | Optional app lock |
| Person gender | Omit gender |
| Budgets | Monthly categories such as Food/Shopping/custom categories |
| Rollover | Start fresh each month |
| Refund spending credit | When the refund arrives |
| Future public platforms | Android and iOS |
| Language | English only |
| Payment allocation | Suggest oldest first, allow changes |
| Excess payment | Offer a split for confirmation |
| Budget period | First day of the calendar month |
| Access model | Ready-to-use app and public source |
| Funding | Free, funded by the project |
| Sharing | Private records only |
| Budget defaults | Soft limits; month-only/future edits; archive/rename; optional deduplicated 80/100 alerts |
| Code reuse | MIT — broad reuse |
| Ownership/recovery | Adopt readable export, restorable backup, preview/deduplication, reversals/archive, identity recovery and 30-day service deletion |
| Whole product | User explicitly: Approve product scope |

Whole-scope approval also adopted ordinary income/expense/transfers/openings/corrections, reimbursements, concise landing/separate demo/contextual onboarding, email OTP/Google/future appropriate iOS login, editable avatars/photos, meaningful dashboard/charts/accessibility, personal reminders/grounded insights, migration review and the release acceptance targets. Details live in scope and acceptance documents, not a second checklist here.

## Architecture requirements and authorization

| Decision | Status |
| --- | --- |
| Architecture + feasibility + stack selection as one coordinated phase | Authorized after scope approval |
| Protected records with server-side financial validation, strict isolation and encrypted storage | Approved; not E2EE |
| Disaster recovery point at most one hour of synchronized data | Approved target, not achieved evidence |
| Focused isolated experiments before final stack | Authorized; do not start full app/prototype changes |
| Windows development; Android testing first; preserve iOS compatibility | Approved |
| Increase capacity without unnecessary stack rebuild | Approved direction |
| Proposed 24-hour disaster restoration time | Recommendation only, not separately approved or tested |
| Flutter + Drift + PostgreSQL/Supabase | Flutter/Drift adopted for alpha; Supabase selected 2026-12-01; remaining native/hosted/cost evidence outstanding |

## Superseding delivery instructions

1. Initial assumptions were first public Android/iOS store release, 50 pilot users and later funding of unavoidable launch costs.
2. Latest clarification replaces the immediate delivery plan: **personal Android use, gradual signed direct installation, up to 500 users, zero starting/pilot budget; no store publication now**.
3. The user's **Redmi 6** becomes the first physical test baseline. Actual device capabilities remain to be measured.
4. Future Android/iOS public readiness remains required. Store membership, immediate iOS distribution and paid production tiers are not current prerequisites.
5. Free tiers are conditional candidates; the clarification does not waive accuracy, privacy, offline/multi-device behaviour, deletion or hourly recovery targets.

The 500-user pilot clarification above is historical and is superseded by the new 50-user initial pilot decision below. Neither registered-user count demonstrates concurrency or operational capacity.

## Documentation decision

User explicitly instructed: stop inaccessible ChatGPT Pages; preserve all completed research, decisions, architecture plans and technical documentation as Markdown in this repository; maintain a single source of truth; do not restart/repeat completed work.

This supersedes earlier instructions to wait for/reconcile Pages. No further Pages action is needed. The frozen history record preserves prior wording only for provenance.

## Working-alpha authorization — 2026-12-01

After reviewing the complete conversation and agreed product scope, the user explicitly agreed to the recommended integrated working-alpha phase. This supersedes the earlier experiments-only restriction for app implementation; the original HTML prototype remains unchanged.

Build real UI and durable local workflows together, then connect identity/backend/synchronization and complete the full approved scope. Do not wait for every hosting issue before producing usable personal builds. Do not replace the agreed product with a disconnected sample UI or call the first checkpoint the complete product.

The immediate checkpoint is account → person → loan → partial repayment → correct dashboard/history → restart persistence. Flutter/Drift/encrypted SQLite are adopted for this alpha, with Android/native acceptance gates still required. PostgreSQL remains the backend architecture; hosted provider/free OTP/hourly recovery choices remain conditional on verification. See [alpha progress](delivery/alpha-progress.md).

## Build ownership — 2026-12-01

Build ownership was clarified on 2026-12-01 after two active chats were found editing the same checkout. The user explicitly selected the continuation chat and authorized a message asking the original chat to stop. The original chat confirmed it stopped, preserved all files and left emulator-5556 untouched. Only the continuation chat now owns edits/builds; completed shared work is retained.

## Provider and web scope clarification — 2026-12-01

The user explicitly selected **Supabase for the database/backend** and **Vercel for hosting the landing page and APK downloads only**. A complete browser finance application is not part of the current release. This supersedes treating Supabase as an undecided provider candidate; it does not imply that hosted identity, synchronization, capacity, email delivery or hourly recovery have been implemented or validated. Preserve existing alternative-provider research as historical comparison rather than restarting stack selection. No deployment or paid provisioning is authorized by this clarification.

## Initial pilot and funding update — 2026-12-01

The owner now selects **zero spending for an initial pilot of up to 50 users**, and intends to invest in infrastructure when usage grows. This supersedes the earlier 500-user initial pilot target and its instruction not to return to 50. It is a new explicit decision, not a revival of archived assumptions. Supabase remains the backend/database; Vercel remains landing/download hosting only; Flutter remains the mobile application. Financial correctness, user isolation, offline conflict handling, deletion and the approved one-hour recovery target are unchanged. A smaller cohort reduces expected load but does not itself prove free OTP delivery or recovery. UI/UX refinement remains a major product priority alongside complete working flows.

## Current physical device — 2026-12-01

The owner reports having a **Redmi 13**, requested the APK before USB testing, and subsequently replied **“all working”** after receiving 0.1.2 and the manual checklist. This establishes owner-reported smoke feedback, not independently observed per-step results. Exact variant, Android/MIUI/HyperOS version, RAM, ABI and timings remain unmeasured. Retain Redmi 6 as the older-device compatibility target pending access. Previous Samsung S22/older emulator observations remain historical. No agent-controlled device installation or instrumented run is claimed.

## Remaining validation

Latest implementation instruction: the owner supplied a connected Supabase project and USB Redmi 13, authorized database/app work, then explicitly requested **authentication screens now, provider settings later**. Preserve that deferral; do not block unrelated app work on SMTP/Google setup. The database foundation may be applied and tested, but unfinished financial RPC/sync access stays denied. No paid infrastructure is authorized. The owner requests uninterrupted progress, concise updates and reduced usage through focused batching and relevant verification.

Broader native migrations/key lifecycle and physical Redmi 6 release profiling; hosted identity/session/authorization; free numeric OTP delivery; multi-device transport/conflicts; capacity and independent hourly recovery/deletion-safe restore. The local linked persistence scenario now passes on Android 8.1/API 27 and 23 desktop tests pass. These remaining items are engineering tasks, not requests to reopen settled product scope.

