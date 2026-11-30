# Decision register

Updated 2026-11-30. This file records status and supersession; [product scope](product/scope.md) owns detailed normative behaviour.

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
| Flutter + Drift + PostgreSQL/Supabase | Leading recommendation; native/hosted/cost gates outstanding |

## Superseding delivery instructions

1. Initial assumptions were first public Android/iOS store release, 50 pilot users and later funding of unavoidable launch costs.
2. Latest clarification replaces the immediate delivery plan: **personal Android use, gradual signed direct installation, up to 500 users, zero starting/pilot budget; no store publication now**.
3. The user's **Redmi 6** becomes the first physical test baseline. Actual device capabilities remain to be measured.
4. Future Android/iOS public readiness remains required. Store membership, immediate iOS distribution and paid production tiers are not current prerequisites.
5. Free tiers are conditional candidates; the clarification does not waive accuracy, privacy, offline/multi-device behaviour, deletion or hourly recovery targets.

Do not reintroduce the old 50-user cap or paid-at-launch assumption from archived research. Do not interpret a 500-user cap as 500 concurrent users or demonstrated capacity.

## Documentation decision

User explicitly instructed: stop inaccessible ChatGPT Pages; preserve all completed research, decisions, architecture plans and technical documentation as Markdown in this repository; maintain a single source of truth; do not restart/repeat completed work.

This supersedes earlier instructions to wait for/reconcile Pages. No further Pages action is needed. The frozen history record preserves prior wording only for provenance.

## Working-alpha authorization — 2026-12-01

After reviewing the complete conversation and agreed product scope, the user explicitly agreed to the recommended integrated working-alpha phase. This supersedes the earlier experiments-only restriction for app implementation; the original HTML prototype remains unchanged.

Build real UI and durable local workflows together, then connect identity/backend/synchronization and complete the full approved scope. Do not wait for every hosting issue before producing usable personal builds. Do not replace the agreed product with a disconnected sample UI or call the first checkpoint the complete product.

The immediate checkpoint is account → person → loan → partial repayment → correct dashboard/history → restart persistence. Flutter/Drift/encrypted SQLite are adopted for this alpha, with Android/native acceptance gates still required. PostgreSQL remains the backend architecture; hosted provider/free OTP/hourly recovery choices remain conditional on verification. See [alpha progress](delivery/alpha-progress.md).

## Build ownership — 2026-12-01

Build ownership was clarified on 2026-12-01 after two active chats were found editing the same checkout. The user explicitly selected the continuation chat and authorized a message asking the original chat to stop. The original chat confirmed it stopped, preserved all files and left emulator-5556 untouched. Only the continuation chat now owns edits/builds; completed shared work is retained.

## Pending technical evidence

Broader native migrations/key lifecycle and physical Redmi 6 release profiling; hosted identity/session/authorization; free numeric OTP delivery; multi-device transport/conflicts; capacity and independent hourly recovery/deletion-safe restore. The local linked persistence scenario now passes on Android 8.1/API 27 and 23 desktop tests pass. These remaining items are engineering tasks, not requests to reopen settled product scope.

