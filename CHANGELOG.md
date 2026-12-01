# Changelog

## Unreleased

- Add email/eight-digit code screens, protected session/PKCE persistence, isolated account vaults and stale identity/route protection. Provider settings remain deferred and preview sending disabled.
- Apply the authorized Supabase foundation: 13 forced-RLS tables, verified session ownership, private profiles and deny-by-default financial grants. Command coverage and canonical sync remain incomplete.
- Add interactive spending visuals based on recorded data, with private, single-category and empty states.
- Add optional private payment reminders, sound/details controls, rescheduling and durable scheduling intent. Budget alerts and notification snooze actions remain pending.
- Add encrypted portable backup/preview/restore with recovery keys, duplicate/ownership checks and transactional rollback, plus explicitly unencrypted readable HTML exports. Native picker and service disaster recovery remain separate validation tasks.

- Add local one-time bills, reviewed full/partial bill payments, bill histories and due-item navigation. Paid portions count in their actual spending months.
- Add existing-debt entry from a person, optional new-loan due dates, monthly budget history/limits and custom categories.
- Add reviewed investment total values and explained account-balance corrections, retaining dated history without inventing income/spending.
- Add saved Device theme / Light / Dark appearance selection, applied immediately and separate from fictional demo preferences.
- Repair the reproduced focused allocation-dialog crash; Apply retains the edited split and Cancel retains the prior split.
- Make inactive sync reject missing/unknown/rejected acknowledgments and refuse to advance over unapplied changes or a new restore epoch. Canonical projection and hosted sync remain unimplemented.
- Reject duplicate obligation creation and bill-payment bypasses, protect current valuations against unsupported backdating, preserve true valuation dates during transfers, and correct monthly limit override/category-clearing semantics.
- Reject balance-correction totals dated before later source/destination movements, preserving exact current balances and correction history.
- Prepare an optional separate `Hisaab Review` Android identity for builds from a different development signing key. Published alpha installs are not silently replaced.

- Show both source and destination accounts in transfer review, with a labelled effective date; verify edit/confirm and 200% text flows.

- Reject reversals that would create negative non-bank balances, preserving linked records and the outbox on failure.
- Permit reversing a loan after its repayments/write-offs are reversed, while retaining protection against active dependent entries.
- Select the explicitly created inline person in the composer and financial review; cancelling keeps the previous selection and draft.
- Promote the repaired audit cases into the normal regression suite, with additional cancellation, dependency and transactional checks.
- Record the latest zero-cost initial pilot of 50 users and later funded growth; retain Supabase and Vercel landing/download scope.

## 0.1.1-alpha — 2026-12-01

First usability iteration after the owner's Samsung S22 feedback. This is still a local working alpha, not the finished product.

- Open the money-action chooser directly from +; remove the intermediate Record money menu and transaction-type dropdown.
- Group everyday actions and personal loans/payments, with consistent plain-language form titles. Keep account/person setup accessible in the same sheet.
- Continue into the selected action after first-account setup.
- Add gentle action press feedback, short destination fades, save progress and optional touch feedback. Respect the device's reduced-motion setting; persist the touch-feedback preference.
- Record the owner's report that 0.1.0 saves and reopens on a Samsung S22. This is a reported smoke result, not full device validation.

The full product scope remains unchanged. Bills/budget interfaces, recovery, authentication, synchronization and broader workflow/design refinement remain in progress.

## 0.1.0-alpha — 2026-12-01

First local working Android checkpoint.

- Added the Flutter Home, People and Money experience, account/person creation, lending/borrowing, partial/full repayment, editable allocations and reviewed excess splits.
- Connected exact financial calculations, encrypted local persistence, linked history, transfers, income/expenses, reversals and privacy masking.
- Added a separate fictional demo, bundled typography, light/dark appearance and accessibility/layout checks.
- Preserved approved product scope, research, architecture and technical experiment evidence in the repository.
- Verified 23 desktop tests, clean analysis and the Android 8.1 native persistence scenario.

Cloud authentication, synchronization, backup, full remaining feature UI and public-release readiness are not included yet. See [progress](docs/delivery/alpha-progress.md).
