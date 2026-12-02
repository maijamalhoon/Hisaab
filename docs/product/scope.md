# Approved product scope

Status: approved as a whole by the user; subsequent delivery clarifications incorporated through 2026-12-01. This document owns current product requirements. Technical choices remain in the architecture documents.

## Purpose and audience

Help adults understand and manage their own money, spending, personal debts and bills without accounting knowledge. Success means accurate understanding and easy completion of useful money tasks. Daily opening frequency alone is not a benefit.

Provide an enjoyable, colourful and accessible mobile experience with concise English copy. Retain the prototype's distinctive typography, palette, custom icons and personality while refining hierarchy, chart meaning and workflows.

## Release sequence and ownership

- Start with personal Android use, then gradually share signed installation links with up to 50 initial pilot users. No Google Play or Apple App Store publication now.
- Supabase is the selected database/backend. Vercel hosts the landing page and APK downloads only; a complete browser finance application is outside the current release.
- The owner currently has a **Redmi 13**, selected for the next physical walkthrough. Retain Redmi 6 as the older-device compatibility/performance target pending access; neither device has current-build evidence yet. Android and iOS remain future public-release targets with equivalent core financial behaviour; immediate iOS pilot distribution is not assumed.
- Zero initial pilot budget; the owner intends to fund capacity as usage grows. Free core access funded by the project; no subscription gate, advertising or sale of financial data. No promise of perpetual free operation.
- Offer a usable operated service and public GitHub source. Ordinary users must not need GitHub accounts, source builds or backend setup.
- MIT is approved for project code. It does not license user data or override third-party licences.
- English only initially. Translation, Urdu and RTL interfaces are deferred.

## Private records and people

One private financial vault per user, used across multiple personal devices. Adding a person does not contact or invite them and does not require their Hisaab account or contacts permission. Shared records, groups and collaboration are deferred.

People require only a name. Relationship is optional. Support standalone and inline creation, edit, search, relevant filters, customizable avatars and retained transaction history. Omit gender.

Preserve separate obligations in both directions with the same person. An optional net summary must never replace the obligations or call both settled merely because net is zero.

## Money and obligations

- Manual recording; Hisaab does not execute payments or import bank feeds.
- Bank accounts, cash wallets and actual savings accounts/holdings. No savings goals or duplicate earmarked assets.
- One currency per user, selected during setup. All records use that currency. Existing values cannot be relabelled by changing currency; no FX or mixed-currency totals.
- Ordinary income, expenses, owned-account transfers, opening balances, explained corrections, reimbursements and reversals.
- New lending/borrowing and settlement update the selected money account and obligation together. Opening an existing debt changes the opening financial picture without inventing a new cash movement.
- Full and partial payments, dates, optional notes and due dates. No due date is not overdue; a due date never posts a payment.
- From a person overview, suggest oldest-recorded same-direction obligations first, with editable allocation before save. Starting from a particular obligation defaults to that obligation.
- Excess payment offers a reviewed split into settlement plus an opposite-direction obligation for the excess. Explicit confirmation is mandatory. The account moves the full amount exactly once. Opposite obligations are never silently offset.
- Conflicting offline payments preserve actual recorded intent and provenance for review; no automatic excess split or silent discard.
- Simple one-time unpaid personal bills. A newly incurred bill adds a liability and reduces net worth without moving cash. Category spending is recognized only as payments are made, including partial payments in their actual months.
- Recoverable spending separates the user's own cost from a receivable. Later repayment of that receivable is not a second expense reduction.
- Forgiveness is a noncash write-off, distinct from settlement. Corrections and reversals retain understandable history and restore every linked effect.
- Archive people/accounts without losing history or open obligations. Permanent personal-data deletion is a separate action.

## Investments

Manual named investment assets/accounts, additions, withdrawals and dated total valuations with history. A contribution transfers owned value; a new valuation changes wealth without claiming cash movement. Show stale valuation dates.

Detailed units/lots, live pricing, trading, calculated investment returns and investment advice are deferred.

## Monthly category budgets

Food, Shopping and customizable categories, one limit per category across accounts. Calendar months start on day one. Repeat configured limits with fresh monthly spending; carry forward neither unused allowance nor overspending.

- Use actual transaction/payment dates, unaffected by offline sync delay or travel.
- Count personal expense components and paid bill portions; exclude transfers, loan principal, investment contributions, valuations and unexplained balance corrections.
- Refunds reduce the original category's spending when money arrives, preserving purchase date/history. Net category spending may be negative.
- Allow over-budget recording; show the excess. Budgets are guidance, not payment blocks.
- Limit changes offer This month only or This and future months. Earlier limits/history remain unchanged.
- Rename/archive categories without losing history; uncategorized spending stays visible.
- Midmonth setup includes already recorded spending with no silent proration.
- Explicit transaction recategorization updates its original month. Changing a bill's future category default does not rewrite earlier payment categories.
- Optional alerts at 80% and 100%, no repeat per threshold/month/category. Crossing both in one save emits only the higher warning; refunds, retries and synchronization do not reissue the same alert.

## First use, access and privacy

Concise landing with clearly fictional, separate demo data; honest source and privacy information. Contextual onboarding gets users to their first account or debt without mandatory profile decoration or notification setup.

Email registration/sign-in with OTP verification; typing, paste and supported autofill; auto-submit once after complete entry. Clear resend/expiry/error recovery. Continue with Google. Preserve an appropriate privacy-preserving iOS login option for future iOS release, including the proposed Sign in with Apple route subject to platform implementation.

Assign a random editable avatar. Permit later photo selection/removal and use after permission denial.

App lock is optional with an explicit skip and later settings. Support four- or six-digit app PIN, suggest six digits, and offer fingerprint/facial authentication only where supported. Identity recovery must not silently erase synced records. Never imply that a forgotten PIN can recover unsynced data without a surviving key.

All users' records stay separate, protected in transit and encrypted in storage. Authorized servers may decrypt records for validation; this is not a zero-knowledge/E2EE promise.

## Home, visuals and interaction

Home clarifies Bank & cash, You are owed, You owe, due soon/overdue items, net worth and budget progress. Expected receipts and investments are not spendable bank cash. A positive-holdings donut has a clear whole, visible selected label/amount/percentage and an equivalent list; liabilities and negative balances are explained separately.

Use meaningful animation, optional haptics and gentle distinctive sounds respecting system settings. No fabricated trends, credit-like score, ungrounded safe-to-spend estimate, repetitive engagement nudges or streaks. Insights show actual inputs and period.

Owner clarification, 2026-12-02: remove explanatory paragraphs and repeated guidance from the app. Communicate through icons, portraits, direction, exact amounts and short labels. Keep action names, financial facts, concise validation and confirmation choices. Technical explanations belong in project documentation.

Support system/light/dark themes, accessible contrast, scalable text, screen readers, visible keyboard focus, colour-independent meaning, reduced motion, usable touch targets and reliable keyboard/back behaviour. Remove unwanted decorative outlines without removing necessary accessibility focus.

## Offline, recovery and ownership

After sign-in, allow viewing and recording/editing normal transactions offline. Clearly distinguish local committed save, pending online acceptance, saved online, failed and needs-review states. Independent records from personal devices survive reconnect; stale financial edits require review.

Readable export and separately restorable backup; preview imports, detect duplicate imports and preserve relationships/operation identity. Prototype migration previews counts, dates, balances and assumptions; old unlinked history is not replayed as fresh money movement. Keep the original backup.

Account recovery requires proof of identity. Sign-out or account switching must not expose another user's records or silently destroy unsynced entries.

Account deletion revokes service access immediately, then removes service-held data and backups within at most 30 days. Include files, conflicts, operation payloads, logs and exports held by the service. Connected devices clear app-held copies upon receiving deletion status; disconnected devices and previous user exports cannot be remotely erased immediately.

Catastrophic server recovery target: at most one hour of latest synchronized data at risk. This is an approved target awaiting an implemented and tested mechanism, not a zero-loss disaster guarantee.

## Reminders

Optional personal one-time payment reminders with chosen time, snooze, reschedule and disable. Ask permission when needed. Default lock-screen previews hide names and amounts. Taps open relevant details after unlock. Denial leaves in-app due items usable.

Reminders never send messages to debtors and never mark a record paid. Delivery depends on OS/device settings. Offline devices may retain stale reminders until synchronization; product copy must not guarantee instantaneous remote cancellation.

## Deferred

Bank linking/imports, payment execution, FX, shared records/groups, debtor messaging, business invoicing, recurring-bill automation, interest/amortization, savings goals, detailed investment holdings/pricing/returns, localization and store distribution are outside the initial pilot.

For exact required outcomes and pilot usability targets see [acceptance criteria](acceptance.md). For the completed visual/source review see [prototype review](prototype-review.md).

