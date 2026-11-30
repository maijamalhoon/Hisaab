# Recovered planning record — 2026-11-30

Historical evidence only. This file preserves previously completed planning and last accessible document snapshots without retrieving Pages. It contains superseded proposals, old scale/distribution assumptions and access-recovery instructions that are no longer active. **Use [the documentation index](../README.md) and its canonical documents for current requirements. Do not treat this archive as another plan or edit it for new decisions.**

The user approved repository Markdown as the source of truth on 2026-11-30. No further Pages reads, writes or reconciliation are required. The latest instructions supersede previous instructions to wait for Pages access.

## hisaabRefundBrief

Hisaab should help people understand their money, track what they owe and expect to receive, and make informed everyday decisions. Refine the existing open source app into a polished, accessible mobile experience people trust and enjoy using.

![]()

# Product vision

- Review the [existing Hisaab application](https://github.com/maijamalhoon/Hisaab) and research finance products, mobile design, user behaviour, and engineering practices in multiple rounds.

- Track bank accounts, cash wallets, savings, investments, payables, receivables, and full or partial payments with accurate calculations and complete history.

- Manage people with names, relationships, customizable avatars, balances and transaction history. Omit gender from person profiles.

- Show available funds, amounts owed, expected receipts, and net worth through clear visuals and interactive charts.

- Refine the landing page, onboarding, email OTP with automatic submission, Google sign in, random customizable avatars, photo uploads, PIN, and supported biometrics.

- Keep each user’s financial data private, separate, secure, and reliably saved.

- Create a colourful visual language with thoughtful typography, icons, cards, buttons, motion, haptics, notifications, sounds, reminders, and useful insights. Respect accessibility and reduce unnecessary wording and decoration.

- Preserve Hisaab’s focus as a simple personal finance tracker and public GitHub project. Resolve product scope first; system architecture, technical feasibility, stack selection and implementation follow after product approval.

# Review findings

The [prototype review and research](https://chatgpt.com/space/page_4064804639748191a75bf4ed8cbcf576) covers every source-defined screen, component and action. Six user-supplied screenshots now establish the static dark-theme appearance of empty/populated Home, People and Money views at wide and narrow capture sizes. The local file is Hisaab.html. Browser policy blocked live preview access; tapping, animation, keyboard, entry sheets and light-theme behaviour remain unverified.

| Retain | Refine | Redesign | Add |
| --- | --- | --- | --- |
| Expressive typography, purple/warm palette, custom icon character, three main destinations, quick sheets, dark mode and reduced motion. | Contrast, money typography, card hierarchy, touch targets, labelled actions, feedback and privacy mode. | Dashboard hierarchy, chart meaning, account detail, bilateral debts, settlement, correction and deletion flows. | Actual account access/recovery, distinct obligations, linked account history, transfers, reminders, export/restore, profile/settings and clear save states. |

The most important correction is financial: a new loan must change the selected account and the debt together. With PKR 10,000 in a bank, lending 2,000 should leave bank 8,000 plus receivable 2,000 and net worth 10,000. The current prototype leaves the bank unchanged and shows net worth 12,000.

# Proposed first release

Approved scope includes:

- Manual transaction recording with automatic linked balances.

- One currency per user.

- Manual investment values and history.

- Savings accounts and holdings without goals.

- One-time unpaid personal bills.

- Bill spending counted as payments are made.

- Opposite obligations kept separate.

- Offline viewing and recording after sign-in.

- Multiple personal devices with synchronization and conflict review.

- Optional app lock with an explicit skip and later setup.

- Person profiles without gender.

- Monthly category budgets with fresh spending totals each month, repeated chosen limits and prior-month history; no rollover.

Other choices in this section remain recommendations awaiting approval. The earlier product vision remains the requested direction; where a recommendation narrows it, the difference is explicit.

**Primary user and outcome.** Serve adults who currently track informal debts and multiple everyday money accounts through memory, messages or notes. Help them answer: What money do I have, who owes me, what do I owe, and what needs attention next? This audience is a hypothesis for a pilot, not a finding about demand or a restriction on the long-term product.

**Manual recording is agreed.** Users record transactions and payments made elsewhere. Hisaab calculates the linked account and obligation balances automatically and maintains their histories. Bank accounts are tracked manually; first-release scope excludes connecting to banks for automatic transaction imports and initiating real payments. Forms and confirmations use Record payment/receipt wording and never imply that money was sent.

**Private people records remain proposed.** Keep a person as the user’s private record, without requiring that person to register. Shared groups and automatic messages to other people remain proposed for later consideration.

**People profiles omit gender.** Omit the gender field; avatar appearance is independently customizable and gender is not inferred from avatars or photos. Support standalone and inline person creation, editing, search and direction/status filters. Name is the only proposed required field; relationship is optional.

**Opposite obligations stay separate.** If a person owes the user 10,000 and the user separately owes them 4,000, preserve both obligations with their own balances and payment histories. Neither is cancelled automatically, even when their net is zero. A net summary may accompany the two directions but must not replace them or imply that either was paid.

**Payments and corrections.** Support full and partial payments with amount, selected account, actual date, optional note, visible allocation and remaining balance. A person-level payment proposes oldest-first allocation for review; an obligation-level payment applies to that obligation. Reject an excess payment in this release with a clear explanation; any excess advance is entered separately. Do not automatically offset opposite debts. Treat forgiveness/write-off as a reviewed noncash adjustment with a reason and visible effect on net worth; never disguise it as payment.

**Existing balances and new events.** Separate Already owed from Money lent/borrowed now. Existing obligations establish the financial starting point without moving cash today. New movements change the account and obligation together. Opening balances, balance corrections and reversals remain visible in history. Due dates are optional and do not post money movement.

**One-time personal bills are in scope.** Include simple manually recorded unpaid personal bills in the first release. Recording an unpaid bill adds to You owe without adding cash; paying it reduces the selected account and remaining bill together. Full and partial payment support follows the requested payment capability.

**Other obligation recommendations.** Support personal loans, recoverable reimbursements and existing owed balances alongside bills. A new reimbursement links the recoverable part to an actual payment so the same outlay is not counted twice. Known origin determines the payment label; unknown historic origins stay labelled Opening balance settlement. Commercial invoices, recurring bill automation, interest schedules and shared expense splitting remain proposed for later consideration.

**Bill spending follows payments.** Count a bill in spending as payments are made. A partial payment counts only the amount paid in that reporting period. The unpaid obligation affects You owe and net worth from the time it is recorded; recording the bill creates no cash expense. Payment reduces the selected account and remaining obligation together, without counting the cost twice.

**Accounts and daily entries.** Include bank, cash and actual savings accounts, account detail/history, manual income, expenses and own-account transfers. Categorize expenses to support the agreed monthly category budgets. Transfers and loan principal movements remain separate from earned income and personal spending. Archive people/accounts and preserve linked history and recoverable corrections. Known unpaid bills enter cash spending as payments are made; recording the bill already affects liabilities/net worth. Separate recoverable amounts from the user’s own expense. Unknown opening-balance settlements remain separately labelled, and summaries disclose incomplete origins.

**Monthly category budgets are in scope.** Users can set monthly spending limits for categories such as Food and Shopping and create custom categories. Budgets use the user’s chosen currency. They describe spending limits rather than money held or reserved: setting a limit changes no account balance and does not reduce cash or net worth.

**Budget calculation proposal.** Show each category’s limit, recorded eligible spending and remaining amount, with a clear month and a route to its transactions. Actual personal expenses and bill payments count when paid, following the agreed bill-spending rule. Own-account transfers, lending/borrowing principal, repayments of loan principal, investment contributions and balance/valuation adjustments do not consume expense budgets. Recoverable outlays must not be counted as the user’s own expense twice. Refund/reimbursement treatment and incomplete categorization need explicit rules.

**Refund timing proposal.** Record merchant refunds on the actual receipt date, linked to the original expense/category where possible. Reduce that category’s spending in the receipt month rather than changing the purchase date. A later-month refund can appear as category credit; it is not earned income and does not create budget rollover. A receipt that settles a separately tracked receivable does not reduce spending again if its recoverable outlay was already excluded. The alternative is to restate the purchase month’s spending; this choice is still open.

**Budgets start fresh each month.** Repeat the chosen category limits for the next month, start that month’s spending total from its own recorded entries, and retain previous months’ limits and results in history. Neither unused allowance nor overspending carries forward. A budget is a soft spending limit: actual expenses can still be recorded after the limit is exceeded.

**Budget details remain proposed.** Use calendar months rather than payday cycles; include already recorded spending if a budget is started midmonth, without silent proration. Offer This month only or This and future months when a limit is edited, preserving earlier limits. Keep unbudgeted/uncategorized spending visible, archive used categories, and keep alerts optional. Refund timing remains the next decision.

**Manual investment values are agreed.** Track named assets or investment accounts, additions, withdrawals, dated manual total-value updates and value history in the user’s chosen currency. Gold, crypto or a brokerage account can be represented as a named manually valued asset/account. Show when the value was last confirmed and distinguish known movements since that valuation. Detailed holdings, quantities, purchase-cost tracking, market-price feeds, gains and return analytics are outside the first release; Hisaab records values rather than executing investment transactions.

**Savings accounts and holdings only are agreed.** Track actual savings accounts and separately held savings, with balances and history. Savings goals, targets, progress and earmarks inside an existing account are outside the first release. Transfers into or out of savings change the affected holdings together and do not create extra assets or change net worth by themselves. The same money must never appear in two holdings at once.

**One currency per user is agreed.** Each user chooses one supported currency during setup. All accounts, obligations, bills, payments, savings, investments and totals use that currency with its appropriate decimal precision. Mixed-currency records and exchange conversion are outside the first release. Existing values must not be silently relabelled as another currency. PKR as a suggested default and the initial supported currency list remain proposals to confirm with the launch audience.

**Negative balances remain a proposal.** Permit legitimate bank overdrafts and negative net worth; review inconsistent negative cash, savings or investment values.

**Dashboard.** Prioritise Bank & cash, You are owed, You owe, and due soon/overdue items; keep net worth and asset composition easy to reach. Bank & cash means signed balances of everyday bank/cash accounts, excluding separately classified savings and investments. Receivables are expected money, not cash available now. Avoid Safe to spend until commitments and a forecasting definition exist. Include a clear route to current-month category budget progress and previous months’ results. Remaining budget is a spending-limit measure and must not be presented as available cash.

Net worth equals signed account balances plus outstanding receivables minus outstanding payables. A bank overdraft is included through its negative balance once. Show both debt directions gross; an optional person net is an additional summary. All measures mean recorded information as of now, with old valuation dates disclosed.

**Charts and insights.** Use one labelled donut for positive owned-account holdings, with an equivalent list; exclude receivables and overdrafts from that composition and explain them separately. Show a history chart only once dated data supports it. Observations can highlight upcoming dues, recorded payments and older valuations, with their inputs/periods. Defer forecasts, health scores, personalized investment advice and artificial trends. History starts from a reliable recorded opening point. Late/backdated corrections remain identifiable; no earlier investment values or complete historical position are invented from today’s balance.

**Navigation and flows.** Retain Home, People and Money, with short visible labels and a global add action that offers the appropriate entry types. Person/account detail gives history and contextual actions; profile opens settings, recovery, privacy, help and export. Do not add a separate tab for every feature. Compact input uses sheets when it fits; long history/detail can use a full screen. Back, close, draft preservation, search, filters and empty/error states belong to the product scope.

**Landing and onboarding.** Create a concise public landing experience, a clearly fictional sample preview, email/Google access and a path to the first useful account or debt. Keep demo data separate. Teach in context; profile customization and notifications do not gate first value. No fabricated testimonials, growth claims or security guarantees. [Apple onboarding guidance](https://developer.apple.com/design/human-interface-guidelines/onboarding?changes=_7) supports brief interactive learning.

**Identity and profile.** Keep the requested email OTP auto-submission once on completion, paste/autofill, resend/error recovery and Google sign-in. Include sign out, returning access, fresh verification for account changes and protection against accidental duplicate accounts. Assign an editable random avatar and allow personal photo selection/removal later.

**App lock is optional.** Offer a prominent setup prompt, an explicit skip and a route to enable it later in Settings. Keep the requested four- or six-digit PIN choice and supported device biometrics; suggest six digits by default. Explain the biometric fallback and forgotten-PIN route. Skipping app lock does not prevent saving financial data. App lock and account sign-in have separate purposes; verify the enabled and skipped paths.

If iOS App Store release is chosen, include an equivalent privacy-preserving sign-in option that satisfies the applicable login rule; Sign in with Apple is the straightforward proposal. Email OTP alone should not be assumed to satisfy that condition. Include accessible in-app account deletion and privacy information. [Apple review guidance, sections 4.8 and 5.1.1](https://developer.apple.com/app-store/review/guidelines/).

**Reminders and feedback.** Include optional one-time obligation reminders, chosen date/time, snooze, reschedule, disable and in-app due items. Ask for notification permission at the first reminder. Default external previews hide names and amounts; reminders never automatically mark payment. Use optional restrained haptics and a gentle distinctive sound where supported, with sound/system preferences respected. Recurring schedules and notification-theme libraries are proposed for later consideration. Completing payment cancels future reminders for that obligation. Reversing payment can reopen it; offer to restore/reschedule reminders rather than sending a surprise immediate alert.

**Privacy and ownership.** Separate each user’s records, protect locked/background views, hide all monetary displays and sensitive chart geometry in privacy mode, minimize profile/permission data, and avoid financial contents in diagnostics. Include account recovery, personal export, a restorable backup, import preview and a careful route to preserve prototype data without replaying historic entries as new money movements. Account deletion must explain device/cloud/backup retention; a 30-day maximum backup-retention target is proposed pending explicit policy and feasibility review.

**Offline viewing and recording are agreed.** An already signed-in user can view saved data and add or edit normal financial entries offline. Show explicit saved-on-device, waiting-to-sync, saved-online and failed states. A confirmed local entry survives relaunch; retries do not create another copy. First sign-in, account recovery and actions needing online confirmation require connectivity. Offline records synchronize when a connection returns.

**Multiple personal devices are agreed.** The same user can use one Hisaab account across personal devices. Independent new records are preserved after synchronization. Conflicting changes to the same financial record retain their versions for review rather than silently overwriting one. If combined offline records would violate a financial rule, such as payments exceeding an obligation, preserve the entered records and show a needs-review state; the excess-payment resolution remains a product decision. These are outcome requirements; system architecture and synchronization design follow after product scope approval.

**Access and distribution.** Recommend one phone platform for the initial public release, selected from the pilot cohort, while keeping both Android and iOS in the product direction. No evidence yet supports choosing one OS first. Provide a responsive public landing/demo and GitHub source/setup documentation; full desktop finance UI is proposed for later consideration. GitHub source access and an installable consumer release are separate deliverables; iOS distribution needs its supported release route. [Apple distribution documentation](https://developer.apple.com/documentation/xcode/distributing-your-app-for-beta-testing-and-releases).

**Open source and running costs.** Recommend free core tracking, an explicit permissive source license and no advertising/data sale. A public repository does not itself establish reuse rights; the [GitHub licensing guide](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/licensing-a-repository) explains the distinction. Exact licence, hosted-service ownership, funding, availability and support commitments require approval. Do not promise permanent free hosted service before these are resolved.

**Quality and success.** Preserve character while meeting accessible focus, contrast, touch, screen-reader, text-size and reduced-motion requirements. Prefer clear money tasks and reliable history over maximizing daily opens or chart counts. English is the proposed first interface language; other languages need demand evidence and a product decision.

# Proposed release acceptance

The [release acceptance scenarios](https://chatgpt.com/space/page_f2f1757f67e08191bb1496897f02a42d) specify financial cases, authentication, ownership/recovery, offline behaviour, notifications, accessibility and pilot tasks. These are proposed targets, not completed tests or published benchmarks.

- Every financial scenario must yield exact, consistent balances across all views and exports, including partial payments, both debt directions, transfers, corrections, negative balances and valuation changes.

- In a proposed 10-person pilot, at least 8 correctly explain the four core money measures and at least 9 complete a loan, partial receipt and own-account transfer without facilitator correction.

- Proposed median first value is within two minutes after authentication; repeat loan/payment entry is under 30 seconds. These targets will be judged alongside accuracy.

- Confirmed saves survive interruption; retries do not duplicate; restore preserves history; account switching does not expose or mix records; deletion follows the stated policy.

- Core flows work with screen reader, applicable keyboard access, 200% text and reduced motion. Provisional response targets require an agreed baseline phone during feasibility review.

- No unresolved incorrect-total, lost-data, cross-user privacy or inaccessible-core-flow defect is acceptable for public release.

# Open questions

- Choose merchant-refund treatment: reduce the original category’s spending in the month the refund arrives (recommended), or restate the original purchase month. Monthly fresh starts, repeating chosen limits and retaining prior-month results are settled. Calendar months, budget limit edit scope, category corrections and notification defaults remain proposals for review. Approve or revise the remaining first-release audience/boundary proposals; group features remain a proposed exclusion.

- Choose the first public phone platform: Android, iOS or both. Then confirm launch audience/regions, interface language and the pilot cohort. Framework and system technology selection remain for the next stage.

- Confirm initial supported currency codes with the launch audience, and approve or revise payment allocation/excess-payment handling, including combined offline payments that exceed a remaining balance. Multiple personal devices with synchronization and conflict review are settled. The other accepted financial and offline scope remains in the relevant sections.

- Optional app lock is settled. Keep the originally requested four-/six-digit PIN choice and supported biometrics, with six digits suggested by default. Confirm privacy and deletion/backup-retention policy, export/recovery expectations and proposed acceptance targets. Establish hosted-service ownership, funding/support and source licence.

- Complete the remaining rendered/device review: entry/payment sheets, person/account detail, light theme, keyboard, large text, assistive access and motion/interaction behaviour. Six screenshots now cover static dark-theme Home, People and Money views. Resolve the observed blank Add control and displaced donut legend icons during later implementation. Recruit pilot users to test workflow and comprehension assumptions.

---

## hisaabBudgetResetBrief

Hisaab should help people understand their money, track what they owe and expect to receive, and make informed everyday decisions. Refine the existing open source app into a polished, accessible mobile experience people trust and enjoy using.

![]()

# Product vision

- Review the [existing Hisaab application](https://github.com/maijamalhoon/Hisaab) and research finance products, mobile design, user behaviour, and engineering practices in multiple rounds.

- Track bank accounts, cash wallets, savings, investments, payables, receivables, and full or partial payments with accurate calculations and complete history.

- Manage people with names, relationships, customizable avatars, balances and transaction history. Omit gender from person profiles.

- Show available funds, amounts owed, expected receipts, and net worth through clear visuals and interactive charts.

- Refine the landing page, onboarding, email OTP with automatic submission, Google sign in, random customizable avatars, photo uploads, PIN, and supported biometrics.

- Keep each user’s financial data private, separate, secure, and reliably saved.

- Create a colourful visual language with thoughtful typography, icons, cards, buttons, motion, haptics, notifications, sounds, reminders, and useful insights. Respect accessibility and reduce unnecessary wording and decoration.

- Preserve Hisaab’s focus as a simple personal finance tracker and public GitHub project. Resolve product scope first; system architecture, technical feasibility, stack selection and implementation follow after product approval.

# Review findings

The [prototype review and research](https://chatgpt.com/space/page_4064804639748191a75bf4ed8cbcf576) covers every source-defined screen, component and action. Six user-supplied screenshots now establish the static dark-theme appearance of empty/populated Home, People and Money views at wide and narrow capture sizes. The local file is Hisaab.html. Browser policy blocked live preview access; tapping, animation, keyboard, entry sheets and light-theme behaviour remain unverified.

| Retain | Refine | Redesign | Add |
| --- | --- | --- | --- |
| Expressive typography, purple/warm palette, custom icon character, three main destinations, quick sheets, dark mode and reduced motion. | Contrast, money typography, card hierarchy, touch targets, labelled actions, feedback and privacy mode. | Dashboard hierarchy, chart meaning, account detail, bilateral debts, settlement, correction and deletion flows. | Actual account access/recovery, distinct obligations, linked account history, transfers, reminders, export/restore, profile/settings and clear save states. |

The most important correction is financial: a new loan must change the selected account and the debt together. With PKR 10,000 in a bank, lending 2,000 should leave bank 8,000 plus receivable 2,000 and net worth 10,000. The current prototype leaves the bank unchanged and shows net worth 12,000.

# Proposed first release

Approved scope includes:

- Manual transaction recording with automatic linked balances.

- One currency per user.

- Manual investment values and history.

- Savings accounts and holdings without goals.

- One-time unpaid personal bills.

- Bill spending counted as payments are made.

- Opposite obligations kept separate.

- Offline viewing and recording after sign-in.

- Multiple personal devices with synchronization and conflict review.

- Optional app lock with an explicit skip and later setup.

- Person profiles without gender.

- Monthly category budgets, including Food, Shopping and custom categories.

Other choices in this section remain recommendations awaiting approval. The earlier product vision remains the requested direction; where a recommendation narrows it, the difference is explicit.

**Primary user and outcome.** Serve adults who currently track informal debts and multiple everyday money accounts through memory, messages or notes. Help them answer: What money do I have, who owes me, what do I owe, and what needs attention next? This audience is a hypothesis for a pilot, not a finding about demand or a restriction on the long-term product.

**Manual recording is agreed.** Users record transactions and payments made elsewhere. Hisaab calculates the linked account and obligation balances automatically and maintains their histories. Bank accounts are tracked manually; first-release scope excludes connecting to banks for automatic transaction imports and initiating real payments. Forms and confirmations use Record payment/receipt wording and never imply that money was sent.

**Private people records remain proposed.** Keep a person as the user’s private record, without requiring that person to register. Shared groups and automatic messages to other people remain proposed for later consideration.

**People profiles omit gender.** Omit the gender field; avatar appearance is independently customizable and gender is not inferred from avatars or photos. Support standalone and inline person creation, editing, search and direction/status filters. Name is the only proposed required field; relationship is optional.

**Opposite obligations stay separate.** If a person owes the user 10,000 and the user separately owes them 4,000, preserve both obligations with their own balances and payment histories. Neither is cancelled automatically, even when their net is zero. A net summary may accompany the two directions but must not replace them or imply that either was paid.

**Payments and corrections.** Support full and partial payments with amount, selected account, actual date, optional note, visible allocation and remaining balance. A person-level payment proposes oldest-first allocation for review; an obligation-level payment applies to that obligation. Reject an excess payment in this release with a clear explanation; any excess advance is entered separately. Do not automatically offset opposite debts. Treat forgiveness/write-off as a reviewed noncash adjustment with a reason and visible effect on net worth; never disguise it as payment.

**Existing balances and new events.** Separate Already owed from Money lent/borrowed now. Existing obligations establish the financial starting point without moving cash today. New movements change the account and obligation together. Opening balances, balance corrections and reversals remain visible in history. Due dates are optional and do not post money movement.

**One-time personal bills are in scope.** Include simple manually recorded unpaid personal bills in the first release. Recording an unpaid bill adds to You owe without adding cash; paying it reduces the selected account and remaining bill together. Full and partial payment support follows the requested payment capability.

**Other obligation recommendations.** Support personal loans, recoverable reimbursements and existing owed balances alongside bills. A new reimbursement links the recoverable part to an actual payment so the same outlay is not counted twice. Known origin determines the payment label; unknown historic origins stay labelled Opening balance settlement. Commercial invoices, recurring bill automation, interest schedules and shared expense splitting remain proposed for later consideration.

**Bill spending follows payments.** Count a bill in spending as payments are made. A partial payment counts only the amount paid in that reporting period. The unpaid obligation affects You owe and net worth from the time it is recorded; recording the bill creates no cash expense. Payment reduces the selected account and remaining obligation together, without counting the cost twice.

**Accounts and daily entries.** Include bank, cash and actual savings accounts, account detail/history, manual income, expenses and own-account transfers. Categorize expenses to support the agreed monthly category budgets. Transfers and loan principal movements remain separate from earned income and personal spending. Archive people/accounts and preserve linked history and recoverable corrections. Known unpaid bills enter cash spending as payments are made; recording the bill already affects liabilities/net worth. Separate recoverable amounts from the user’s own expense. Unknown opening-balance settlements remain separately labelled, and summaries disclose incomplete origins.

**Monthly category budgets are in scope.** Users can set monthly spending limits for categories such as Food and Shopping and create custom categories. Budgets use the user’s chosen currency. They describe spending limits rather than money held or reserved: setting a limit changes no account balance and does not reduce cash or net worth.

**Budget calculation proposal.** Show each category’s limit, recorded eligible spending and remaining amount, with a clear month and a route to its transactions. Actual personal expenses and bill payments count when paid, following the agreed bill-spending rule. Own-account transfers, lending/borrowing principal, repayments of loan principal, investment contributions and balance/valuation adjustments do not consume expense budgets. Recoverable outlays must not be counted as the user’s own expense twice. Refund/reimbursement treatment and incomplete categorization need explicit rules.

**Budget month behaviour remains open.** Recommend repeating chosen category limits each month with fresh spending totals and no automatic rollover; retain prior-month results in history. The alternative carries unused category allowance into the next month. Editing limits, refund timing, category changes and notification preferences remain proposals to resolve after the basic month rule.

**Manual investment values are agreed.** Track named assets or investment accounts, additions, withdrawals, dated manual total-value updates and value history in the user’s chosen currency. Gold, crypto or a brokerage account can be represented as a named manually valued asset/account. Show when the value was last confirmed and distinguish known movements since that valuation. Detailed holdings, quantities, purchase-cost tracking, market-price feeds, gains and return analytics are outside the first release; Hisaab records values rather than executing investment transactions.

**Savings accounts and holdings only are agreed.** Track actual savings accounts and separately held savings, with balances and history. Savings goals, targets, progress and earmarks inside an existing account are outside the first release. Transfers into or out of savings change the affected holdings together and do not create extra assets or change net worth by themselves. The same money must never appear in two holdings at once.

**One currency per user is agreed.** Each user chooses one supported currency during setup. All accounts, obligations, bills, payments, savings, investments and totals use that currency with its appropriate decimal precision. Mixed-currency records and exchange conversion are outside the first release. Existing values must not be silently relabelled as another currency. PKR as a suggested default and the initial supported currency list remain proposals to confirm with the launch audience.

**Negative balances remain a proposal.** Permit legitimate bank overdrafts and negative net worth; review inconsistent negative cash, savings or investment values.

**Dashboard.** Prioritise Bank & cash, You are owed, You owe, and due soon/overdue items; keep net worth and asset composition easy to reach. Bank & cash means signed balances of everyday bank/cash accounts, excluding separately classified savings and investments. Receivables are expected money, not cash available now. Avoid Safe to spend until commitments and a forecasting definition exist.

Net worth equals signed account balances plus outstanding receivables minus outstanding payables. A bank overdraft is included through its negative balance once. Show both debt directions gross; an optional person net is an additional summary. All measures mean recorded information as of now, with old valuation dates disclosed.

**Charts and insights.** Use one labelled donut for positive owned-account holdings, with an equivalent list; exclude receivables and overdrafts from that composition and explain them separately. Show a history chart only once dated data supports it. Observations can highlight upcoming dues, recorded payments and older valuations, with their inputs/periods. Defer forecasts, health scores, personalized investment advice and artificial trends. History starts from a reliable recorded opening point. Late/backdated corrections remain identifiable; no earlier investment values or complete historical position are invented from today’s balance.

**Navigation and flows.** Retain Home, People and Money, with short visible labels and a global add action that offers the appropriate entry types. Person/account detail gives history and contextual actions; profile opens settings, recovery, privacy, help and export. Do not add a separate tab for every feature. Compact input uses sheets when it fits; long history/detail can use a full screen. Back, close, draft preservation, search, filters and empty/error states belong to the product scope.

**Landing and onboarding.** Create a concise public landing experience, a clearly fictional sample preview, email/Google access and a path to the first useful account or debt. Keep demo data separate. Teach in context; profile customization and notifications do not gate first value. No fabricated testimonials, growth claims or security guarantees. [Apple onboarding guidance](https://developer.apple.com/design/human-interface-guidelines/onboarding?changes=_7) supports brief interactive learning.

**Identity and profile.** Keep the requested email OTP auto-submission once on completion, paste/autofill, resend/error recovery and Google sign-in. Include sign out, returning access, fresh verification for account changes and protection against accidental duplicate accounts. Assign an editable random avatar and allow personal photo selection/removal later.

**App lock is optional.** Offer a prominent setup prompt, an explicit skip and a route to enable it later in Settings. Keep the requested four- or six-digit PIN choice and supported device biometrics; suggest six digits by default. Explain the biometric fallback and forgotten-PIN route. Skipping app lock does not prevent saving financial data. App lock and account sign-in have separate purposes; verify the enabled and skipped paths.

If iOS App Store release is chosen, include an equivalent privacy-preserving sign-in option that satisfies the applicable login rule; Sign in with Apple is the straightforward proposal. Email OTP alone should not be assumed to satisfy that condition. Include accessible in-app account deletion and privacy information. [Apple review guidance, sections 4.8 and 5.1.1](https://developer.apple.com/app-store/review/guidelines/).

**Reminders and feedback.** Include optional one-time obligation reminders, chosen date/time, snooze, reschedule, disable and in-app due items. Ask for notification permission at the first reminder. Default external previews hide names and amounts; reminders never automatically mark payment. Use optional restrained haptics and a gentle distinctive sound where supported, with sound/system preferences respected. Recurring schedules and notification-theme libraries are proposed for later consideration. Completing payment cancels future reminders for that obligation. Reversing payment can reopen it; offer to restore/reschedule reminders rather than sending a surprise immediate alert.

**Privacy and ownership.** Separate each user’s records, protect locked/background views, hide all monetary displays and sensitive chart geometry in privacy mode, minimize profile/permission data, and avoid financial contents in diagnostics. Include account recovery, personal export, a restorable backup, import preview and a careful route to preserve prototype data without replaying historic entries as new money movements. Account deletion must explain device/cloud/backup retention; a 30-day maximum backup-retention target is proposed pending explicit policy and feasibility review.

**Offline viewing and recording are agreed.** An already signed-in user can view saved data and add or edit normal financial entries offline. Show explicit saved-on-device, waiting-to-sync, saved-online and failed states. A confirmed local entry survives relaunch; retries do not create another copy. First sign-in, account recovery and actions needing online confirmation require connectivity. Offline records synchronize when a connection returns.

**Multiple personal devices are agreed.** The same user can use one Hisaab account across personal devices. Independent new records are preserved after synchronization. Conflicting changes to the same financial record retain their versions for review rather than silently overwriting one. If combined offline records would violate a financial rule, such as payments exceeding an obligation, preserve the entered records and show a needs-review state; the excess-payment resolution remains a product decision. These are outcome requirements; system architecture and synchronization design follow after product scope approval.

**Access and distribution.** Recommend one phone platform for the initial public release, selected from the pilot cohort, while keeping both Android and iOS in the product direction. No evidence yet supports choosing one OS first. Provide a responsive public landing/demo and GitHub source/setup documentation; full desktop finance UI is proposed for later consideration. GitHub source access and an installable consumer release are separate deliverables; iOS distribution needs its supported release route. [Apple distribution documentation](https://developer.apple.com/documentation/xcode/distributing-your-app-for-beta-testing-and-releases).

**Open source and running costs.** Recommend free core tracking, an explicit permissive source license and no advertising/data sale. A public repository does not itself establish reuse rights; the [GitHub licensing guide](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/licensing-a-repository) explains the distinction. Exact licence, hosted-service ownership, funding, availability and support commitments require approval. Do not promise permanent free hosted service before these are resolved.

**Quality and success.** Preserve character while meeting accessible focus, contrast, touch, screen-reader, text-size and reduced-motion requirements. Prefer clear money tasks and reliable history over maximizing daily opens or chart counts. English is the proposed first interface language; other languages need demand evidence and a product decision.

# Proposed release acceptance

The [release acceptance scenarios](https://chatgpt.com/space/page_f2f1757f67e08191bb1496897f02a42d) specify financial cases, authentication, ownership/recovery, offline behaviour, notifications, accessibility and pilot tasks. These are proposed targets, not completed tests or published benchmarks.

- Every financial scenario must yield exact, consistent balances across all views and exports, including partial payments, both debt directions, transfers, corrections, negative balances and valuation changes.

- In a proposed 10-person pilot, at least 8 correctly explain the four core money measures and at least 9 complete a loan, partial receipt and own-account transfer without facilitator correction.

- Proposed median first value is within two minutes after authentication; repeat loan/payment entry is under 30 seconds. These targets will be judged alongside accuracy.

- Confirmed saves survive interruption; retries do not duplicate; restore preserves history; account switching does not expose or mix records; deletion follows the stated policy.

- Core flows work with screen reader, applicable keyboard access, 200% text and reduced motion. Provisional response targets require an agreed baseline phone during feasibility review.

- No unresolved incorrect-total, lost-data, cross-user privacy or inaccessible-core-flow defect is acceptable for public release.

# Open questions

- Resolve monthly category-budget behaviour: reset category spending each month with no rollover (recommended), or carry unused allowance forward. Refund timing, limit edits/history, category changes and budget notifications also need rules. Gender omission and budget inclusion are settled. Approve or revise the remaining first-release audience/boundary proposals; group features remain a proposed exclusion.

- Choose the first public phone platform: Android, iOS or both. Then confirm launch audience/regions, interface language and the pilot cohort. Framework and system technology selection remain for the next stage.

- Confirm initial supported currency codes with the launch audience, and approve or revise payment allocation/excess-payment handling, including combined offline payments that exceed a remaining balance. Multiple personal devices with synchronization and conflict review are settled. The other accepted financial and offline scope remains in the relevant sections.

- Optional app lock is settled. Keep the originally requested four-/six-digit PIN choice and supported biometrics, with six digits suggested by default. Confirm privacy and deletion/backup-retention policy, export/recovery expectations and proposed acceptance targets. Establish hosted-service ownership, funding/support and source licence.

- Complete the remaining rendered/device review: entry/payment sheets, person/account detail, light theme, keyboard, large text, assistive access and motion/interaction behaviour. Six screenshots now cover static dark-theme Home, People and Money views. Resolve the observed blank Add control and displaced donut legend icons during later implementation. Recruit pilot users to test workflow and comprehension assumptions.

---

## hisaabAuditRead

The prototype has a recognizable identity worth retaining. Its main refinement need is a clearer financial model and more understandable, forgiving interactions. This review covers every source-defined screen and action; the recommendations are product proposals awaiting approval.

# Review coverage

The supplied local file is named Hisaab.html, rather than index.html. The [repository contents](https://github.com/maijamalhoon/Hisaab) contain Hisaab.html and a short README. The prototype is treated as an interactive design reference throughout.

The entire HTML, CSS, templates, event map, calculations, and persistence paths were read. Local SHA256: 65AF28423DFF54A4D96FDC872E8DDA8182437A8BA4B56ECC4080D4B17B9D1E3D. Source references below use the [current prototype](https://github.com/maijamalhoon/Hisaab/blob/main/Hisaab.html). No prototype files were changed.

The browser security policy blocked opening the local file. The review therefore establishes source-defined behaviour, rather than observed rendering, animation quality, keyboard appearance, or device behaviour. Those checks remain part of product validation; no rendered walkthrough or real-user study has been completed.

# Screen and interaction inventory

| Surface | Current behaviour from source | Recommended treatment |
| --- | --- | --- |
| Global visual language | Bricolage Grotesque; purple, lagoon, coral, mango, sky and orange; custom SVGs; rounded asymmetric cards; generous shadows. | Retain the recognizable type and colour character. Refine typography for long numbers, lighten repeated shadows, and vary hierarchy through whitespace, lists, and selective cards. Do not require every surface to repeat the same shape. |
| App shell | Narrow mobile layout capped at 480 px, safe-area padding, floating bottom navigation, global add button. | Retain the three main destinations. Add short visible Home, People, Money labels and selected-state semantics. Add profile/settings access. Validate small phones, keyboard, large text and wider layouts later. |
| Header | App name, small yellow/green sync dot, hide-amount button on Home. | Replace the unexplained dot with accessible save status when relevant. Keep privacy controls consistent across money views. The eye button must say Show amounts when hidden. |
| Home hero | Net worth leads; large animated value; balance-scale illustration compares net receivables and payables. | Lead with bank and cash plus what needs attention. Keep net worth accessible. Retain the scale as optional brand illustration only if people understand its meaning; it must not imply net worth, liquidity, or financial health. |
| Summary tiles | To get, To pay, Available; compact currency values. | Show You are owed, You owe, and Bank & cash with tappable details. Separate all outstanding amounts from amounts due in the chosen period. Use full precision in detail views. |
| Asset donut | Positive bank, cash, savings, investments and receivables; liabilities/negative balances omitted. Legend buttons select a segment value. | Redesign with a named positive whole, a visible category label, amount and percentage, and an equivalent list. Exclude expected receipts from spendable money. Show liabilities separately. |
| Donut interaction | Rings look clickable, but no ring action is wired. Legend selection changes only the amount; the stored segment name is unused. | Make ring and legend interaction consistent or make the ring clearly illustrative. Every selection must state what it represents and where the total comes from. |
| Home people list | Four largest absolute net person balances; relative progress bars without a stated goal. | Show due soon/overdue obligations first, with a route to all people. Replace unexplained progress bars with due dates or actual repayment progress on a specific obligation. |
| Home empty state | Money icon and small icon-only add-account button. | One welcoming action with a short label and a choice to add an account or existing debt. No zero-filled charts or invented demo trend in real data. |
| People list | Sorted by absolute net balance; initials avatar, name, relation, coloured amount. Settled people remain. | Retain compact rows and avatars. Add name search and All, Owed to me, I owe, Settled filters. Show both directions when present; do not depend on colour. |
| People empty state | Icon and plus button open the transaction composer. | Add person independently from a transaction. Require only a name, with optional relationship and avatar. |
| Person detail | Bottom sheet with initials, name/relation, net amount, Settle, add, trash, dated history. | Make a readable person overview with separate directions, open obligations, completed history and edit/archive access. Use a full detail surface if the history outgrows a sheet. |
| Add entry composer | Horizontal person chips; New person chip; Name/Relation inputs; Lent/Received/Borrowed/Paid types; amount, note, date and checkmark. | Retain quick contextual entry and large amount. Add a searchable selector, a clearly named action, account selection for money movement, and explicit labels. Distinguish existing obligations from money moving now. |
| Create person within entry | New person is saved only with a valid positive transaction. Colours cycle through six values; initials only. | Preserve inline creation as a convenience, and add standalone creation and editing. Random editable avatars and personal photo settings are new capabilities. Gender is not used by any existing flow. |
| Entry validation | Invalid input shakes the save button. Generic numeric parsing accepts malformed strings; no field error or currency label. | Explain errors next to the affected field, preserve other inputs, and use currency-aware finite amounts. Avoid requiring users to infer what a shake means. |
| Settlement | One tap adds a payment matching the entire net person balance using today, without account, allocation or review. | Replace with Record payment/receipt: amount, account, effective date, obligation allocation and remaining balance. Opening a payment flow must never post it. |
| Transaction history | Reverse chronological person entries with kind, note/date and amount; delete icon on every row. No editing/details/filtering. | Retain a readable timeline. Add clear direction, linked account/obligation and payment detail, date grouping, correction and reversal. Move destructive actions away from ordinary row use. |
| Delete and undo | Transaction deletion offers a four-second Undo backed by one in-memory item. Person/account deletion requires a second trash tap within three seconds, with no explanatory text. Person deletion removes all entries. | Prefer archive for people/accounts, preserve history, and make corrections recoverable beyond a transient toast. Use clear review for irreversible personal-data deletion. |
| Money overview | Total held plus a two-column grid of bank, cash, savings and investment balances. | Retain distinct account types and colour character. Give each account a history and as-of date. Consider list layout when names/numbers need space. |
| Account editor | Opening an account goes straight to editable type/name/balance; a new account defaults to Bank; blank name falls back to type. | Open account detail first. Separate initial balance, normal transactions, investment value update and balance correction. Preserve an explanation of changes. |
| Account validation | Blank/malformed balance may become zero; negative balances accepted for every account type. | Require an intentional balance. Allow legitimate bank overdrafts and negative net worth. Cash/savings cannot silently become negative; review or reclassify inconsistent records. |
| Bottom sheets | Backdrop closes; grab handle is visual; no drag code, explicit close control, Escape/back handling, dialog semantics, focus containment/restoration or draft protection. | Use predictable close/back and keyboard behaviour. Preserve drafts on interruption; confirm discard only when needed. The handle must reflect supported gestures. |
| Feedback | Button press scale, entry animations, 700 ms count-up, chart/bar transitions, shake and toast. Reduced motion CSS exists. | Keep short meaningful feedback. Avoid replaying money count-up on every navigation. Add optional haptics; keep success/failure readable without motion or sound. |
| Privacy mode | Text-formatting helpers mask values. Chart proportions, scale tilt and raw account amount input remain visible. | Define Hide amounts as masking all displayed monetary values outside intentional reveal/edit. Conceal sensitive chart geometry or hide the chart. It is a shoulder-surfing aid, separate from app lock. |
| Appearance | Follows system dark/light mode; manual-theme CSS exists without a settings control. | Retain system default and reduced motion. Add System/Light/Dark preference. Verify contrast in each theme and selected state. |
| Persistence and sync | One local snapshot, silent save errors, optional host-specific sync, whole-state replacement based on client time. | Require explicit saved-on-device, pending, saved-online and failed states. Confirmed entries must survive relaunch. Conflicts cannot silently discard money records. Technical design comes later. |

# Financial behaviour that needs a product decision

**Account movement must accompany new lending and repayment.** Today, person entries never change accounts, yet net worth adds account balances and person receivables. This makes the shown net worth misleading unless the user performs a separate manual correction. See tot at line 89 and saveE/settle at lines 122–125.

| Action | Current prototype result | Proposed correct result |
| --- | --- | --- |
| Start with PKR 10,000 bank | Net worth 10,000 | Net worth 10,000 |
| Lend PKR 2,000 from that bank | Bank 10,000, receivable 2,000, net worth 12,000 | Bank 8,000, receivable 2,000, net worth 10,000 |
| Receive PKR 500 into that bank | Bank still 10,000, receivable 1,500, net worth 11,500 | Bank 8,500, receivable 1,500, net worth 10,000 |

**Net zero does not mean all obligations are closed.** A person who owes the user 10,000 while the user owes them 4,000 currently appears as one 6,000 receivable. Preserve both obligations, show a net summary only as an additional explanation, and defer automatic offsets.

**Opening history differs from current movement.** Adding a debt already outstanding must not withdraw or deposit money today. A new loan changes an account and an obligation together. Future due dates do not mean future money has already moved.

**Savings purpose differs from money location.** An actual savings account is a holding. A future holiday goal inside a bank account is an allocation of the same holding. Counting both would inflate net worth.

**Transfers, repayments and valuations differ from income and spending.** Moving owned money, lending principal, borrowing principal and repaying principal should not inflate earned income or everyday spending. Investment valuation changes affect wealth without claiming cash moved.

# Accessibility and clarity findings

Computed from the declared light-theme colour values, green amounts on white have about 2.32:1 contrast, coral amounts about 2.97:1, muted text on white about 4.16:1, and white on lagoon about 2.32:1. These are source-colour checks, not a complete rendered accessibility audit. They show that preserving the palette requires changing how some colours are used.

[W3C contrast guidance](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html) sets 4.5:1 for normal text and 3:1 for qualifying large text. [Visible focus guidance](https://www.w3.org/WAI/WCAG22/Understanding/focus-visible.html) supports a deliberate keyboard indicator. [Android accessibility guidance](https://developer.android.com/guide/topics/ui/accessibility/apps) recommends 48 dp touch areas; the prototype contains controls of 30–42 CSS pixels, which need mobile-size review rather than a direct dp-to-CSS compliance claim.

Further requirements are persistent labels, direction in words, announced save/errors, modal focus management, chart text alternatives, scalable text and stable layout under the keyboard. Existing navigation aria-labels, escaping of user strings and reduced motion support are useful foundations.

# Capabilities to add

Landing and sample preview; onboarding; actual email/Google account access; recovery and sign out; profile/avatar/photo settings; PIN and supported biometrics; reminders and notification settings; person editing/search; distinct obligations and due dates; linked full/partial payments; account history; income/expenses/transfers; balance corrections; investment as-of values; transparent insights; export/recovery; prototype migration; privacy/settings/help and in-app account deletion are absent from the prototype.

# Research and implications

Two research rounds covered the prototype baseline and then debt/payment/product boundaries. Official product documentation establishes existing patterns; the proposed Hisaab choices below are judgments to validate with target users.

| Evidence | Implication for Hisaab |
| --- | --- |
| [Splitwise introduction](https://kb.splitwise.com/getting-started/how-do-i-use-splitwise) distinguishes recorded outside payments from supported payment integrations. | Use Record payment/receipt and state that Hisaab records money moved elsewhere. |
| [Splitwise debt simplification](https://kb.splitwise.com/balances-and-expenses/what-is-simplify-debts) changes payment paths while preserving group totals. | Do not import group simplification into private person histories by default. |
| [Tricount management](https://help.tricount.com/articles/how-can-i-manage-my-tricounts-and-expenses) distinguishes reimbursements as transfers. | Separate debt settlement from ordinary spending and social group features. |
| [Spendee transfers](https://help.spendee.com/article/234-transfers) treats transfers between owned wallets separately from income/expense. | Own-account movement should preserve net worth and avoid inflating cash-flow totals. |
| [Wallet goals](https://support.budgetbakers.com/hc/en-us/articles/7181571852690-Setting-up-Goals) do not move funds. | Defer earmarked goals while keeping actual savings accounts. |
| [YNAB investment tracking](https://support.ynab.com/en_us/tracking-investment-accounts-a-guide-r1Bzjxd05) supports manually updated investment balances. | Offer optional manual current values and dates before holdings/pricing/return analytics. |
| [Copilot dashboard](https://help.copilot.money/en/articles/6045480-dashboard-tab-overview) distinguishes upcoming items, budget progress and monthly income/spend. | Give measures explicit meaning and time periods; do not borrow budget-based Free to Spend wording without the required inputs. |
| [Apple onboarding](https://developer.apple.com/design/human-interface-guidelines/onboarding?changes=_7) favours short interactive learning. | Move optional avatar/security customization out of the critical first-value path. |
| [Apple chart guidance](https://developer.apple.com/design/human-interface-guidelines/charting-data) ties chart choice to a meaningful task. | Keep a donut for a clear positive whole; do not manufacture history or add charts merely to fill space. |
| [Accessible authentication](https://www.w3.org/WAI/WCAG22/Understanding/accessible-authentication-minimum.html) supports paste and autofill of verification codes. | Auto-submit once on completion while preserving correction, paste and recovery. |
| [Apple notifications](https://developer.apple.com/design/human-interface-guidelines/notifications) favours timely value and protection of sensitive information. | Ask in context, hide names/amounts by default and avoid repetitive nudges. |
| [CFPB financial well-being](https://www.consumerfinance.gov/consumer-tools/financial-well-being/about/) centres control, obligations, resilience and goals. | Judge success by comprehension and successful money tasks. Daily opening frequency alone does not establish benefit. |

# Unverified product hypotheses

The proposed first audience is people managing informal loans and several everyday money accounts through memory, notes or messages. Neither demand in a particular country nor adoption, retention, language preference or willingness to maintain records has been established.

Task-based validation should compare existing debt versus a new loan, both directions of debt with one person, payment allocation, savings location versus goals, and the four dashboard measures. Visual walkthrough on supported phones remains necessary before approving detailed UI treatment.

---

## hisaabAcceptanceRead

These are proposed release gates for the scope in the main brief. They describe user-visible outcomes and evidence needed before release; no implementation, architecture or test framework is selected here.

# Financial acceptance scenarios

Use PKR for these illustrative examples. Run each scenario independently unless the table says it continues a previous row. All screens, account histories, person histories, charts and exports must agree at full precision.

| ID | Starting point and action | Required result |
| --- | --- | --- |
| F01 | Bank 10,000; lend 2,000 from bank to A. | Bank 8,000; A owes 2,000; net worth 10,000. Lending principal is not everyday spending. |
| F02 | Continue F01; receive 500 into bank. | Bank 8,500; A owes 1,500; net worth 10,000; payment and remaining amount visible. Receipt of principal is not earned income. |
| F03 | Continue F02; receive remaining 1,500. | Bank 10,000; obligation closed; full history retained; net worth 10,000. |
| F04 | Bank 10,000; borrow 3,000 from B into bank. | Bank 13,000; owe B 3,000; net worth 10,000. Borrowing is not earned income. |
| F05 | Continue F04; repay 1,000 from bank. | Bank 12,000; owe B 2,000; net worth 10,000. Repayment principal is not ordinary expense. |
| F06 | Bank 10,000 already reflects past events; add existing 2,000 receivable. | Bank stays 10,000; receivable 2,000; opening financial picture becomes 12,000, with no invented present-day cash movement or earned income. |
| F07 | Bank 10,000; add existing 2,000 payable. | Bank stays 10,000; payable 2,000; net worth 8,000. Creation date and optional due date are distinct. |
| F08 | A owes 10,000; user separately owes A 4,000. | Show 10,000 owed to user and 4,000 owed by user; optional net 6,000. Neither obligation disappears; no automatic offset. |
| F09 | A has two same-direction obligations of 1,000 and 2,000; record 1,500 from person overview. | Preview allocation of 1,000 to the older and 500 to the newer, or let user change it. Save closes first and leaves 1,500 on second. |
| F10 | Outstanding 1,000; enter payment 1,200. | Explain excess; do not silently reverse the debt direction. Proposed first release asks the user to correct the payment and record any 200 advance separately. |
| F11 | Bank 10,000; transfer 1,000 to cash. | Bank 9,000; cash 1,000; no income/expense; net worth unchanged. Transfer has one understandable linked record across both accounts. |
| F12 | Bank 10,000; record ordinary expense 200; then income 500. | Bank 10,300; expense 200; income 500; net worth rises by 300. |
| F13 | Bank 10,000; move 2,000 to an actual savings account. | Bank 8,000; savings 2,000; net worth 10,000. A named purpose alone cannot add another 2,000 asset. |
| F14 | Bank 8,000; investments 2,000; move 1,000 from bank as an investment contribution. | Bank 7,000; recorded investment value increases to 3,000, pending user reconciliation with a fresh total valuation; net worth 10,000. Contribution is not income or market gain. |
| F15 | Investments recorded at 3,000; user supplies current total value 3,300 as of today. | Value 3,300; valuation change 300; no cash/income entry. Show date; do not label 300 as a calculated investment return. |
| F16 | Bank balance −500; cash 200; receivable 100. | Bank & cash −300; net worth −200. Overdraft is included once, and excluded from a positive asset donut with its treatment explained. |
| F17 | Record payment 500 against an obligation, then reverse it. | Both account and remaining obligation return exactly to their earlier values. Original and reversal remain understandable. |
| F18 | Correct account balance from 8,000 to 7,900. | Show a dated −100 adjustment with explanation; net worth changes by −100. Do not silently overwrite history or classify the correction as known spending. |
| F19 | Reverse a receipt which was later corrected or allocated across obligations. | Review affected records; no negative remaining debt, orphan payment or one-sided account change. Refuse an ambiguous correction with a clear next step. |
| F20 | Open a fully paid, archived, or net-zero person. | History remains available. A person with both directions open is not called settled merely because their net is zero. |
| F21 | Bank 10,000; pay an expense of 1,200, of which 800 is recoverable from A. | Bank 8,800; A owes 800; net worth 9,600. Show actual cash out 1,200 and recoverable share 800; the user’s own cost is 400. Do not create a second 800 withdrawal. Later reimbursement changes cash and receivable equally, without earned income. |
| F22 | Receivable 1,000; user forgives 200. | Receivable 800; net worth decreases by 200; cash unchanged. Show a noncash write-off with a reason. Forgiveness of the user’s own payable similarly changes debt and net worth without inventing cash movement. |
| F23 | Opening obligation has an unknown origin; record settlement. | Account and obligation update together. Label cash movement as settlement of an opening balance, without guessing that it is loan principal, earned income or ordinary spending. |

# Amounts, dates and history

- Accept finite positive amounts for ordinary entries, zero for an explicitly entered opening balance/value, and negative balances only where the account meaning permits them. Reject nonfinite values, unsupported precision and out-of-range values with a field message.

- Parse supported separators completely. If the chosen locale supports 1,000, treat it as one thousand; otherwise explain the invalid format. Never parse it as 1. Reject 123abc and 1e309. With a two-decimal currency, do not silently turn 1.005 into 1.00.

- Show an unambiguous currency code where needed. Full detail, review and export retain precise values; compact dashboard labels cannot change calculations.

- A chosen currency applies consistently to every account and obligation. Once financial records exist, first release does not allow a currency change that merely relabels the existing values.

- Due dates can be absent. No due date is not overdue. Future due dates never post a payment. Recorded money movements use an actual effective date; future expected movement remains separate.

- Backdated corrections update affected histories consistently. An event before an account’s opening date must explain the mismatch and ask the user to correct the dates or opening balance.

- Date-only obligations do not move to a different calendar day when time zone changes. Reminder time is explicit; overdue status follows the chosen local day. Same-day and same-time history has stable ordering.

- Duplicate taps, retries, reconnection and relaunch never create a second copy of the same confirmed entry.

# First use and authentication

- Landing shows the app’s real purpose, an honest fictional example, a clear start action, sign-in access and source link. It makes no unverified security, popularity or financial-outcome claim.

- Sample data stays clearly separate from personal data. Leaving a demo requires no data deletion, and no sample transaction appears in a new personal account.

- Email verification supports typing, paste and available autofill. A complete code submits once, announces progress, and prevents duplicate verification. Invalid, expired and superseded codes give a recoverable message.

- A user can change a mistyped email, resend within explained limits, cancel Google sign-in and retry without losing entered setup details. Resend does not create a second account.

- Returning through a different supported sign-in method never silently creates or merges a financial vault. Any linking requires proof of control of the existing account.

- After authentication, a user can add an account or existing obligation without completing a profile designer or enabling notifications.

- Random avatar assignment works automatically. User can edit avatar, display name and photo later, remove a selected photo, and use the app after denying photo access.

- Proposed app lock is optional with a prominent recommendation, six digits by default, the requested four-digit choice and supported biometrics. Retry limits, unsupported devices, biometric cancellation, forgotten PIN and recovery all need a clear route without destroying cloud records. Final lock policy remains a product decision.

- Sign out, session expiry and switching users cannot reveal another user’s data or upload it into the new user’s account. Recovery and email changes require fresh identity checks. iOS login options must satisfy the applicable platform review requirements.

# Reliability and data ownership

- Saved on device and saved online are distinguishable promises. A confirmed local save survives closing and reopening; a remote save is not claimed before it is confirmed. A failed save retains the draft and gives a retry path.

- An already signed-in user can view previously saved data and record normal money entries offline. First sign-in, account recovery and actions requiring online confirmation explain why a connection is needed.

- Independent records created on different devices both remain after reconnecting. Conflicting edits to the same financial record trigger an understandable review rather than silent replacement.

- A reconnect, app update, interrupted save or service outage cannot lose a confirmed entry or leave only half of a transfer/payment recorded. The eventual test method will be specified during architecture.

- Export includes people, accounts, obligations, payments, adjustments, dates, currency and valuation history. A restorable backup reproduces exact balances and relations; a human-readable export is understandable without Hisaab.

- Prototype migration previews counts, dates, amounts and assumptions before confirmation. Existing balances are preserved; disconnected old entries are not replayed as fresh money movement. The original backup remains available, and importing the same backup twice is detected.

- Archiving preserves history and open obligations. Permanent account deletion is separately named, confirmed, accessible in-app and explains what happens to cloud records, device copies and retained backups. Proposed maximum backup retention after deletion is 30 days, subject to feasibility and the published policy; it is not an existing guarantee.

# Reminders, insights and privacy

- Due dates and reminders are optional and separate. A user can choose time, snooze, reschedule or disable a reminder without changing the financial record. A paid/reversed/deleted obligation does not leave obsolete scheduled reminders.

- Notification permission is requested when a user enables a reminder. Denial leaves in-app due items usable. Reminder taps open the relevant detail after any required unlock.

- Default lock-screen content contains no person name or amount. Detailed previews require an explicit preference. Notification delivery is subject to device settings; Hisaab never marks a debt paid because a notification was acted on or dismissed.

- First release sends no automatic message, invitation or debt reminder to another person. New people require no account, phone number or contacts permission.

- Optional sounds/haptics respect system settings and can be disabled. One distinctive gentle sound can be offered where supported; sound is never the sole feedback for success or failure.

- Insights show their input and period: outstanding due amounts, recorded payments, or old valuation dates. Sparse data produces a helpful empty state. No fabricated trend, credit-like score, investment instruction or unsupported safe-to-spend claim.

- Hide amounts covers totals, rows, chart labels and sensitive chart proportions. Intentional reveal/edit is explicit. Background previews and locked screens follow the promised privacy setting.

- No financial record, note, contact name or photo appears in public logs, example data or diagnostics. Any optional usage research uses explicit consent and excludes sensitive record contents.

# Usability and accessibility release gates

The targets below are proposals for an early pilot, not industry benchmarks. Recruit 10 adults who actually manage informal debts and at least two money accounts, including users who rely on accessibility features. If a smaller pilot is necessary, report exact counts instead of presenting the results as population estimates.

| Gate | Proposed evidence |
| --- | --- |
| Comprehension | At least 8 of 10 correctly explain Bank & cash, You are owed, You owe and Net worth, including why a new loan does not increase wealth. |
| Core tasks | At least 9 of 10 independently create a loan, record a partial receipt and transfer between owned accounts without facilitator correction. |
| First value | Median time to one useful saved account/debt is at most two minutes after successful authentication, excluding external email delivery. |
| Repeat entry | Median repeat loan/payment entry is under 30 seconds, with amount/account/direction correct. |
| Mistake recovery | All financial scenario checks pass, and all pilot users can find how to correct or reverse a mistaken payment after a short task prompt. |
| Accessibility | Core flows work with screen reader, keyboard where applicable, 200% text, reduced motion and colour-independent cues; applicable WCAG 2.2 AA checks pass. Mobile targets aim for the platform’s recommended touch size. |
| Screen coverage | Validate smallest supported phone, long names, large/negative amounts, long histories, offline/empty/loading/error states, light/dark themes and keyboard-open forms. No essential value/action is clipped. |
| Responsiveness | Provisional target: visible local feedback within 100 ms and normal local save acknowledgment within 500 ms on the agreed baseline phone. Device/OS support matrix and load profile remain open until feasibility review. |
| Release blockers | No unresolved issue causing incorrect totals, data loss, duplicate movements, cross-user exposure or inability to finish a core accessible flow. |
| Operational trust | Successful recovery/restore exercise, tested support contact, honest privacy notice and clear availability/source/setup information before public release. |

Retest changed journeys after pilot issues are fixed. Behavioural success matters more than a particular number of charts, animations or daily visits. A larger longitudinal study would be needed to support claims about retention or better financial outcomes.

---

## hisaabProductScopeAccepted

```json
{
  "status": "Product scope accepted as a whole by user",
  "audience": "Adults managing their own money, spending, bills and personal obligations. Keep language plain and avoid accounting prerequisites.",
  "settled": [
    "Android and iOS; English only; ready-to-use hosted app plus public GitHub source; free at launch funded by the project; MIT for project code.",
    "Private user-owned records, no shared groups/invitations or messages to debtors.",
    "Manual transaction entry; accurate linked balances/history; no bank imports or actual payment execution.",
    "One chosen currency per user, no mixed-currency records or FX conversion.",
    "People profiles omit gender; avatars customizable independently.",
    "Opposite obligations remain separate; optional net summary cannot replace them.",
    "Full/partial payment; oldest-recorded allocation suggested for review/change; excess split explicitly confirmed as settlement plus amount owed back.",
    "One-time unpaid personal bills; net worth/liability reflects creation; spending only as paid, in actual payment month.",
    "Manual investment accounts/assets with additions/withdrawals, dated total values/history; no detailed holdings/live prices/returns.",
    "Actual savings accounts/holdings only, no savings-goal earmarking.",
    "Offline viewing/add/edit after sign-in, explicit local vs online save status; multiple devices, retain conflicts for review.",
    "Optional app lock with explicit skip and later setup; requested 4/6 digit PIN and supported biometrics.",
    "Monthly Food/Shopping/custom category budgets across accounts; calendar months; repeat limits/reset monthly spending; preserve history; no rollover.",
    "Refund category credit in actual receipt month; preserve purchase date; no earned-income treatment.",
    "Budgets permit spending over limit; month-only vs ongoing limit edits; category rename/archive keeps history; optional nonrepeating 80/100% alerts; uncategorized spending visible.",
    "Readable export/restorable backup/import preview/duplicate detection; reversals linked; archive preserves history; verified recovery.",
    "Account deletion revokes service access immediately; delete service-held records/backups <=30 days; offline caches clear on receiving status; prior exports/disconnected devices explicitly limited."
  ],
  "proposalsForWholeReview": [
    "Name alone required for people; relationship optional; standalone/inline creation; edit, search, filters.",
    "Manual ordinary income/expense, owned-account transfers, opening balances and explained corrections; principal/valuations excluded from personal expense budgets.",
    "Recoverable reimbursements separated from user's own cost, settle receivable without second budget credit; prototype migration previews opening balances/history without replaying old account movements.",
    "Concise landing and separate fictional demo, contextual onboarding, email OTP auto-submit once with paste/autofill/error recovery, Google and equivalent privacy-preserving iOS sign-in (Sign in with Apple proposed), editable random avatar/photo picker later.",
    "Home prioritizes bank/cash, owed to/by user, due soon/overdue, net worth and budget progress. Positive holdings donut/list; no invented trends, no safe-to-spend claim. Preserve prototype identity/refine accessible typography and hierarchy.",
    "Optional one-time obligation reminders with chosen date/time, snooze/disable, protected previews; optional haptics/gentle sounds respecting OS preferences; concise insights based on recorded data.",
    "No advertising, financial-data sale, financial scoring, investment recommendations, business invoicing, recurring-bill automation, interest/amortization schedules, or marketing/engagement streaks.",
    "Budget setup midmonth includes already recorded entries and no silent proration; explicit transaction recategorization updates its original month; bill-category default changes do not rewrite previous payments."
  ],
  "proposedAcceptance": [
    "Exact balances across all existing financial scenarios, all UI views/history/exports including both directions, splits, partial payments, reversals, refunds and valuation changes.",
    "Confirmed local entries survive interruption; retries/imports don't duplicate; offline/device conflicts preserve records; linked movements never half-save.",
    "Export/restore round-trip exact data, archived history preserved, cross-user isolation, protected enabled app lock and account recovery, deletion <=30 days.",
    "Both Android/iOS: core flows screen-reader accessible, text scaling, reduced motion, correct keyboard/back focus, contrast and colour-independent meaning. No core action clipped.",
    "10-person adult pilot: >=8 understand cash/receivables/payables/net worth, >=9 complete loan/partial receipt/owned transfer unaided; median first value <=2 minutes after auth and repeat entry <=30seconds. Proposed targets not observed facts.",
    "No unresolved incorrect-total, lost-data, duplicate-movement, cross-user exposure or inaccessible-core-task defect at release."
  ],
  "laterStageResponsibilities": [
    "Architecture, stack, sync/conflict mechanics, auth/security verification, compatible dependency/assets licences.",
    "Cost/capacity/operations, distribution support and privacy implementation feasibility; revisit scope openly if a promise cannot be met.",
    "Supported currency catalogue/appropriate precision and OS/device support matrix; these do not change one-currency product scope.",
    "Rendered full-flow review on devices and real-user validation remain pending; six screenshots validate static dark-theme appearance only."
  ],
  "pageAccess": "Canonical Pages remain unreadable with page_read_forbidden; all recent decisions are pending reconciliation, not saved back to brief. Do not create a replacement canonical brief.",
  "approvedVia": "Approve product scope",
  "latestAcceptedDecisions": [
    {
      "decision": "Android and iOS for first public release",
      "detail": "Same core financial features on both; acceptance requires platform-specific review of authentication, app lock/biometrics, offline sync, notifications, accessibility and all core financial flows. No stack selection or implementation authorized."
    },
    {
      "decision": "English only at launch",
      "detail": "All first-release app copy, onboarding, authentication, reminders, budgets, errors/help and public landing content in English. Translation/Urdu/RTL not first-release requirements. Architecture/stack remains unselected."
    },
    {
      "decision": "Oldest-first payment allocation with review",
      "detail": "When recording a payment from the person overview across several same-direction obligations, suggest oldest-recorded first; show per-obligation allocation and remaining amounts, allow changes before save. Payment initiated from a specific obligation applies there by default. Opposite-direction obligations remain separate and are not automatically offset. F09 acceptance reflects approved allocation rule."
    },
    {
      "decision": "Confirmed split for excess payments",
      "detail": "If a recorded payment exceeds eligible outstanding obligations after visible allocation, offer a reviewed split into settlement and an opposite-direction obligation for the amount owed back. User confirms explicitly or corrects amount/allocation; never silently flip direction, treat excess as earned income, or double-record the account movement. Replaces earlier unapproved rejection/separate-entry proposal in main brief and F10.",
      "acceptance": "Person owes user 1,000; actual receipt 1,200: review settlement 1,000 and new payable 200, receiving account +1,200 exactly once; original receivable closes, payable remains; net worth unchanged. Mirror for outgoing overpayment: payable closes and new receivable for excess. Include full review/cancel, reversal of linked split and prevention of duplicate retries.",
      "offline": "When independently recorded offline payments together exceed remaining obligation, preserve both actual movements and their provenance. Mark reconciliation needed, offer allocation/split for explicit review; do not discard real cash or auto-net opposite obligations."
    },
    {
      "decision": "Calendar-month budget periods",
      "detail": "Budget periods begin on the first calendar day and end on the last. The recorded expense/payment/refund date determines its period. Limits repeat with no unused/overspent allowance rollover; prior periods retain history. User-selectable start dates and payday cycles are outside the first release.",
      "acceptance": "A payment dated November 30 is included in November; a payment dated December 1 is included in December. Offline sync delay or travel does not silently redate the transaction. Beginning a month creates no financial movement."
    },
    {
      "decision": "Ready-to-use app and public source",
      "detail": "First public release offers installable Android and iOS apps with ordinary registration and an operated online service supporting the agreed synchronization/recovery features. Ordinary users need no server or backend setup. Publish source on GitHub. This does not promise supported self-hosting deployment tooling or indefinite free hosting; licence, funding/pricing, operator and support terms remain open.",
      "acceptance": "A nondeveloper can install, register, create records and sync across personal devices without a GitHub account, source checkout or infrastructure configuration. Source link is discoverable and release/setup information accurately distinguishes hosted use from developer source access."
    },
    {
      "decision": "Free hosted service at launch funded by the project",
      "detail": "At launch, ordinary users pay nothing for the agreed hosted feature scope; the project owner and/or sponsors cover service operation. No paid-hosting flow or subscription gate is in first-release scope. Cost estimates, sustainable capacity and operating budget are for later feasibility review. This is not an indefinite free-hosting guarantee. Funding does not authorize using ads or selling financial data; neither is agreed.",
      "acceptance": "Onboarding and the agreed core financial, offline and cross-device features are usable without payment/subscription setup. Landing/help accurately describe free launch access without claiming perpetual free operation. Public source availability remains agreed."
    },
    {
      "decision": "Private records only",
      "detail": "Each user independently manages private people, accounts, obligations, budgets and transaction history. Adding another person does not invite/contact them or require their account. Notifications/reminders go only to the owning user. Shared groups, invitations, collaborative editing, debtor messaging and shared financial views are outside first-release scope. Multiple devices belonging to the same account remain supported and are not shared-user collaboration.",
      "acceptance": "Creating a person triggers no invitation, contact lookup or external message. Another signed-in account cannot view/edit the user's financial records. Reminder setup targets the owning user only; no group-sharing UI is present."
    },
    {
      "decision": "Budget interaction defaults",
      "detail": "Allow actual expenses above a budget limit and show amount over. Limit edits offer This month only or This and future months, preserving earlier limits. Categories can be renamed and archived without losing history. Budget alerts optional at 80% and 100%, without repeated warnings at the same threshold. One category limit across accounts; uncategorized spending remains visible.",
      "acceptance": "At 110% of a limit, save expense successfully and show the excess. Editing one month leaves earlier limits intact. Rename/archive retains linked transactions and historic results. One expense crossing 80% and 100% emits only the higher optional warning; refunds/retries/sync do not repeat that warning. Expenses from bank and cash combine in the same category budget exactly once.",
      "boundary": "Other research proposals not part of the user's five-row approval (such as midmonth proration details) remain proposals unless already independently agreed."
    },
    {
      "decision": "MIT licence for project code",
      "detail": "Project code will be published with the MIT licence, allowing broad reuse including commercial/proprietary derivatives subject to licence terms. Implementation later adds the licence and accurate copyright holder notice. This does not license user financial records or override third-party asset/dependency licences. No repository file change is authorized during planning.",
      "acceptance": "Public release source includes MIT licence and correct notices; third-party code/assets carry compatible documented permissions. App/landing source links are discoverable."
    },
    {
      "decision": "Data ownership and recovery requirements",
      "detail": "Readable personal export and restorable backup, import preview and duplicate detection; payment reversals with explained linked-balance effects; forgiveness separate from payment; archive people/accounts without losing history or open obligations; identity verification before access recovery; forgotten-PIN recovery must not silently erase synced records.",
      "deletion": "Revoke service access immediately and delete service-held financial records and backups within a maximum 30 days. App-held offline data clears when the device receives deletion status; explicitly disclose that disconnected devices and prior user exports cannot be remotely erased immediately. Confirm implementation can meet this product policy during feasibility; do not weaken it silently.",
      "acceptance": "Export/restore reproduces exact balances/history/links; duplicate import doesn't duplicate money. Reverse a payment and restore every affected balance. Archive keeps history and open debts. Deletion revokes sessions/access and service data/backups meet 30-day ceiling, with stated offline/export limitation. Recovery requires proof of account control and preserves synced records."
    }
  ],
  "wholeScopeAcceptance": {
    "status": "accepted by user as a whole",
    "userResponse": "Approve product scope",
    "scopeVersion": "Consolidated review delivered immediately before acceptance, including agreed scope table, remaining recommendation bullets and proposed release acceptance gates.",
    "includes": "All consolidated product requirements and the listed remaining recommendations now accepted, including ordinary income/expense/transfers/openings/reimbursements/corrections, name-only required person profiles, search/edit/filter, landing/demo/contextual onboarding, requested OTP/Google plus appropriate privacy-preserving iOS login, avatar/photo, dashboard/charts/accessibility, private reminders/grounded insights, consistent budgets, reviewed prototype migration, no advertising/data sales/fabricated trends/financial scoring, and release gates.",
    "releaseGateClarification": "10-person pilot thresholds are approved targets, not completed research; exact balances, reliability/restore/isolation/deletion, accessible Android/iOS core flows and no critical financial/data/privacy defects remain release criteria.",
    "boundaries": "Architecture/stack/security implementation and cost/capacity/device/version support feasibility follow next. No application implementation, prototype modification, repository licence mutation, publishing or deployment has occurred.",
    "pageStatus": "Cannot save acceptance, reconcile pending decisions, or set plans status done because canonical Page reads return page_read_forbidden. Preserve canonical Page identity and reconcile on restored access."
  }
}
```

---

## hisaabWholeScopeReview

```json
{
  "status": "Product scope ready for whole review; not accepted as a whole yet",
  "audience": "Adults managing their own money, spending, bills and personal obligations. Keep language plain and avoid accounting prerequisites.",
  "settled": [
    "Android and iOS; English only; ready-to-use hosted app plus public GitHub source; free at launch funded by the project; MIT for project code.",
    "Private user-owned records, no shared groups/invitations or messages to debtors.",
    "Manual transaction entry; accurate linked balances/history; no bank imports or actual payment execution.",
    "One chosen currency per user, no mixed-currency records or FX conversion.",
    "People profiles omit gender; avatars customizable independently.",
    "Opposite obligations remain separate; optional net summary cannot replace them.",
    "Full/partial payment; oldest-recorded allocation suggested for review/change; excess split explicitly confirmed as settlement plus amount owed back.",
    "One-time unpaid personal bills; net worth/liability reflects creation; spending only as paid, in actual payment month.",
    "Manual investment accounts/assets with additions/withdrawals, dated total values/history; no detailed holdings/live prices/returns.",
    "Actual savings accounts/holdings only, no savings-goal earmarking.",
    "Offline viewing/add/edit after sign-in, explicit local vs online save status; multiple devices, retain conflicts for review.",
    "Optional app lock with explicit skip and later setup; requested 4/6 digit PIN and supported biometrics.",
    "Monthly Food/Shopping/custom category budgets across accounts; calendar months; repeat limits/reset monthly spending; preserve history; no rollover.",
    "Refund category credit in actual receipt month; preserve purchase date; no earned-income treatment.",
    "Budgets permit spending over limit; month-only vs ongoing limit edits; category rename/archive keeps history; optional nonrepeating 80/100% alerts; uncategorized spending visible.",
    "Readable export/restorable backup/import preview/duplicate detection; reversals linked; archive preserves history; verified recovery.",
    "Account deletion revokes service access immediately; delete service-held records/backups <=30 days; offline caches clear on receiving status; prior exports/disconnected devices explicitly limited."
  ],
  "proposalsForWholeReview": [
    "Name alone required for people; relationship optional; standalone/inline creation; edit, search, filters.",
    "Manual ordinary income/expense, owned-account transfers, opening balances and explained corrections; principal/valuations excluded from personal expense budgets.",
    "Recoverable reimbursements separated from user's own cost, settle receivable without second budget credit; prototype migration previews opening balances/history without replaying old account movements.",
    "Concise landing and separate fictional demo, contextual onboarding, email OTP auto-submit once with paste/autofill/error recovery, Google and equivalent privacy-preserving iOS sign-in (Sign in with Apple proposed), editable random avatar/photo picker later.",
    "Home prioritizes bank/cash, owed to/by user, due soon/overdue, net worth and budget progress. Positive holdings donut/list; no invented trends, no safe-to-spend claim. Preserve prototype identity/refine accessible typography and hierarchy.",
    "Optional one-time obligation reminders with chosen date/time, snooze/disable, protected previews; optional haptics/gentle sounds respecting OS preferences; concise insights based on recorded data.",
    "No advertising, financial-data sale, financial scoring, investment recommendations, business invoicing, recurring-bill automation, interest/amortization schedules, or marketing/engagement streaks.",
    "Budget setup midmonth includes already recorded entries and no silent proration; explicit transaction recategorization updates its original month; bill-category default changes do not rewrite previous payments."
  ],
  "proposedAcceptance": [
    "Exact balances across all existing financial scenarios, all UI views/history/exports including both directions, splits, partial payments, reversals, refunds and valuation changes.",
    "Confirmed local entries survive interruption; retries/imports don't duplicate; offline/device conflicts preserve records; linked movements never half-save.",
    "Export/restore round-trip exact data, archived history preserved, cross-user isolation, protected enabled app lock and account recovery, deletion <=30 days.",
    "Both Android/iOS: core flows screen-reader accessible, text scaling, reduced motion, correct keyboard/back focus, contrast and colour-independent meaning. No core action clipped.",
    "10-person adult pilot: >=8 understand cash/receivables/payables/net worth, >=9 complete loan/partial receipt/owned transfer unaided; median first value <=2 minutes after auth and repeat entry <=30seconds. Proposed targets not observed facts.",
    "No unresolved incorrect-total, lost-data, duplicate-movement, cross-user exposure or inaccessible-core-task defect at release."
  ],
  "laterStageResponsibilities": [
    "Architecture, stack, sync/conflict mechanics, auth/security verification, compatible dependency/assets licences.",
    "Cost/capacity/operations, distribution support and privacy implementation feasibility; revisit scope openly if a promise cannot be met.",
    "Supported currency catalogue/appropriate precision and OS/device support matrix; these do not change one-currency product scope.",
    "Rendered full-flow review on devices and real-user validation remain pending; six screenshots validate static dark-theme appearance only."
  ],
  "pageAccess": "Canonical Pages remain unreadable with page_read_forbidden; all recent decisions are pending reconciliation, not saved back to brief. Do not create a replacement canonical brief."
}
```

---

## hisaabPendingPageUpdates

```json
{
  "brief_id": "page_b6ec3009136c8191a23407d0d2440fd1",
  "acceptance_id": "page_f2f1757f67e08191bb1496897f02a42d",
  "reason": "Current Pages connection returned page_read_forbidden for both canonical brief and acceptance page; comments also inaccessible. No supported alternate ordinary Page read/edit route found.",
  "accepted": [
    {
      "decision": "Android and iOS for first public release",
      "detail": "Same core financial features on both; acceptance requires platform-specific review of authentication, app lock/biometrics, offline sync, notifications, accessibility and all core financial flows. No stack selection or implementation authorized."
    },
    {
      "decision": "English only at launch",
      "detail": "All first-release app copy, onboarding, authentication, reminders, budgets, errors/help and public landing content in English. Translation/Urdu/RTL not first-release requirements. Architecture/stack remains unselected."
    },
    {
      "decision": "Oldest-first payment allocation with review",
      "detail": "When recording a payment from the person overview across several same-direction obligations, suggest oldest-recorded first; show per-obligation allocation and remaining amounts, allow changes before save. Payment initiated from a specific obligation applies there by default. Opposite-direction obligations remain separate and are not automatically offset. F09 acceptance reflects approved allocation rule."
    },
    {
      "decision": "Confirmed split for excess payments",
      "detail": "If a recorded payment exceeds eligible outstanding obligations after visible allocation, offer a reviewed split into settlement and an opposite-direction obligation for the amount owed back. User confirms explicitly or corrects amount/allocation; never silently flip direction, treat excess as earned income, or double-record the account movement. Replaces earlier unapproved rejection/separate-entry proposal in main brief and F10.",
      "acceptance": "Person owes user 1,000; actual receipt 1,200: review settlement 1,000 and new payable 200, receiving account +1,200 exactly once; original receivable closes, payable remains; net worth unchanged. Mirror for outgoing overpayment: payable closes and new receivable for excess. Include full review/cancel, reversal of linked split and prevention of duplicate retries.",
      "offline": "When independently recorded offline payments together exceed remaining obligation, preserve both actual movements and their provenance. Mark reconciliation needed, offer allocation/split for explicit review; do not discard real cash or auto-net opposite obligations."
    },
    {
      "decision": "Calendar-month budget periods",
      "detail": "Budget periods begin on the first calendar day and end on the last. The recorded expense/payment/refund date determines its period. Limits repeat with no unused/overspent allowance rollover; prior periods retain history. User-selectable start dates and payday cycles are outside the first release.",
      "acceptance": "A payment dated November 30 is included in November; a payment dated December 1 is included in December. Offline sync delay or travel does not silently redate the transaction. Beginning a month creates no financial movement."
    },
    {
      "decision": "Ready-to-use app and public source",
      "detail": "First public release offers installable Android and iOS apps with ordinary registration and an operated online service supporting the agreed synchronization/recovery features. Ordinary users need no server or backend setup. Publish source on GitHub. This does not promise supported self-hosting deployment tooling or indefinite free hosting; licence, funding/pricing, operator and support terms remain open.",
      "acceptance": "A nondeveloper can install, register, create records and sync across personal devices without a GitHub account, source checkout or infrastructure configuration. Source link is discoverable and release/setup information accurately distinguishes hosted use from developer source access."
    },
    {
      "decision": "Free hosted service at launch funded by the project",
      "detail": "At launch, ordinary users pay nothing for the agreed hosted feature scope; the project owner and/or sponsors cover service operation. No paid-hosting flow or subscription gate is in first-release scope. Cost estimates, sustainable capacity and operating budget are for later feasibility review. This is not an indefinite free-hosting guarantee. Funding does not authorize using ads or selling financial data; neither is agreed.",
      "acceptance": "Onboarding and the agreed core financial, offline and cross-device features are usable without payment/subscription setup. Landing/help accurately describe free launch access without claiming perpetual free operation. Public source availability remains agreed."
    },
    {
      "decision": "Private records only",
      "detail": "Each user independently manages private people, accounts, obligations, budgets and transaction history. Adding another person does not invite/contact them or require their account. Notifications/reminders go only to the owning user. Shared groups, invitations, collaborative editing, debtor messaging and shared financial views are outside first-release scope. Multiple devices belonging to the same account remain supported and are not shared-user collaboration.",
      "acceptance": "Creating a person triggers no invitation, contact lookup or external message. Another signed-in account cannot view/edit the user's financial records. Reminder setup targets the owning user only; no group-sharing UI is present."
    },
    {
      "decision": "Budget interaction defaults",
      "detail": "Allow actual expenses above a budget limit and show amount over. Limit edits offer This month only or This and future months, preserving earlier limits. Categories can be renamed and archived without losing history. Budget alerts optional at 80% and 100%, without repeated warnings at the same threshold. One category limit across accounts; uncategorized spending remains visible.",
      "acceptance": "At 110% of a limit, save expense successfully and show the excess. Editing one month leaves earlier limits intact. Rename/archive retains linked transactions and historic results. One expense crossing 80% and 100% emits only the higher optional warning; refunds/retries/sync do not repeat that warning. Expenses from bank and cash combine in the same category budget exactly once.",
      "boundary": "Other research proposals not part of the user's five-row approval (such as midmonth proration details) remain proposals unless already independently agreed."
    },
    {
      "decision": "MIT licence for project code",
      "detail": "Project code will be published with the MIT licence, allowing broad reuse including commercial/proprietary derivatives subject to licence terms. Implementation later adds the licence and accurate copyright holder notice. This does not license user financial records or override third-party asset/dependency licences. No repository file change is authorized during planning.",
      "acceptance": "Public release source includes MIT licence and correct notices; third-party code/assets carry compatible documented permissions. App/landing source links are discoverable."
    },
    {
      "decision": "Data ownership and recovery requirements",
      "detail": "Readable personal export and restorable backup, import preview and duplicate detection; payment reversals with explained linked-balance effects; forgiveness separate from payment; archive people/accounts without losing history or open obligations; identity verification before access recovery; forgotten-PIN recovery must not silently erase synced records.",
      "deletion": "Revoke service access immediately and delete service-held financial records and backups within a maximum 30 days. App-held offline data clears when the device receives deletion status; explicitly disclose that disconnected devices and prior user exports cannot be remotely erased immediately. Confirm implementation can meet this product policy during feasibility; do not weaken it silently.",
      "acceptance": "Export/restore reproduces exact balances/history/links; duplicate import doesn't duplicate money. Reverse a payment and restore every affected balance. Archive keeps history and open debts. Deletion revokes sessions/access and service data/backups meet 30-day ceiling, with stated offline/export limitation. Recovery requires proof of account control and preserves synced records."
    },
    {
      "decision": "Protected records with server validation",
      "detail": "Encrypt device/cloud storage and network connections; server may decrypt financial contents to validate atomic commands. Owners isolated; operations restricted/audited; not zero-knowledge E2EE. Root/server privileged access technically capable and must be controlled; client PIN and OAuth not substitutes for authorization.",
      "phase": "architecture"
    },
    {
      "decision": "Hourly disaster recovery target",
      "phase": "architecture",
      "detail": "Initialpilot targets recoverypoint <=1hour of latest synced records after catastrophic serverfailure. Additional monitored backups needed; dailybackupalone insufficient. Exact backupimplementation/cost and validation still pending. No implication of measured achievedRPO or zero-lossdisasterguarantee.",
      "acceptance": "Measure age of the actual recoverable database snapshot/checkpoint within the latest successfully completed, decryptable off-site backup, not merely the schedule or completion timestamp. Restore and verify financial data, file coverage, operation IDs, auth configuration and erasure controls. Failed-run alerts and retry margin required."
    }
  ],
  "next_open_question": "Available physical Android/iPhone test devices and access to Mac",
  "reconcile": "Read canonical Page and comments once access returns; replace proposed one-platform release text, resolve platform open question, add agreed Android/iOS scope and corresponding acceptance. Preserve any intervening edits; do not create replacement brief.",
  "proposalToDiscuss": {
    "status": "Unapproved package",
    "rules": [
      "Readable personal export plus restorable backup; preview imports; detect duplicate imports; preserve prototype data without replaying old entries as fresh account movements.",
      "Archive people/accounts while retaining history and debts; reversals/corrections restore linked balances; distinguish forgiveness from payment.",
      "In-app account deletion removes access immediately and explains deletion schedule for server data, retained backups and reconnecting devices; exact schedule remains a product decision before scope closure.",
      "Recovery requires renewed identity verification; forgot-PIN route must not silently erase synced records; explicit saved-on-device and online statuses remain required.",
      "No ads or sale of financial data proposed; sensitive names/amounts/notes/photos excluded from public logs and optional usage diagnostics."
    ]
  },
  "wholeScopeAcceptance": {
    "status": "accepted by user as a whole",
    "userResponse": "Approve product scope",
    "scopeVersion": "Consolidated review delivered immediately before acceptance, including agreed scope table, remaining recommendation bullets and proposed release acceptance gates.",
    "includes": "All consolidated product requirements and the listed remaining recommendations now accepted, including ordinary income/expense/transfers/openings/reimbursements/corrections, name-only required person profiles, search/edit/filter, landing/demo/contextual onboarding, requested OTP/Google plus appropriate privacy-preserving iOS login, avatar/photo, dashboard/charts/accessibility, private reminders/grounded insights, consistent budgets, reviewed prototype migration, no advertising/data sales/fabricated trends/financial scoring, and release gates.",
    "releaseGateClarification": "10-person pilot thresholds are approved targets, not completed research; exact balances, reliability/restore/isolation/deletion, accessible Android/iOS core flows and no critical financial/data/privacy defects remain release criteria.",
    "boundaries": "Architecture/stack/security implementation and cost/capacity/device/version support feasibility follow next. No application implementation, prototype modification, repository licence mutation, publishing or deployment has occurred.",
    "pageStatus": "Cannot save acceptance, reconcile pending decisions, or set plans status done because canonical Page reads return page_read_forbidden. Preserve canonical Page identity and reconcile on restored access."
  },
  "architecturePhase": {
    "status": "Research comparison and initial technical design ready for discussion",
    "authorization": "User explicitly requested system architecture, technical feasibility and tech stack selection as one coordinated phase after approved product scope.",
    "startingBudget": 0,
    "changesAllowed": "Planning/research documents only; no implementation, existing prototype edits, service provisioning, paid signups or deployment authorized.",
    "investigations": [
      "Mobile/client comparison",
      "Financial domain and exact arithmetic",
      "Local encrypted persistence and outbox",
      "Authoritative atomic sync, idempotency and conflicts",
      "Auth/OTP/OAuth/app lock/recovery/isolation",
      "Free-tier/SMTP/storage/backups/device/store feasibility",
      "Phased cost/capacity gates"
    ],
    "openQuestion": null,
    "sourceFacts": [
      {
        "url": "https://developer.apple.com/programs/enroll/",
        "fact": "Apple Developer Program normally99USD/member-year; regional prices, eligible fee waivers.",
        "verified": "2026-11-30"
      },
      {
        "url": "https://support.google.com/googleplay/android-developer/answer/6112435?hl=en",
        "fact": "Play Console registration25USD once.",
        "verified": "2026-11-30"
      },
      {
        "url": "https://supabase.com/docs/guides/auth/auth-smtp",
        "fact": "Default SMTP not production; team-recipient restriction,2emails/hour; custom SMTP needed.",
        "verified": "2026-11-30"
      }
    ],
    "budgetDecision": "Zero now; fund unavoidable launch costs later",
    "budgetRule": "Use existing resources and no-cost development allowances. Identify store memberships, SMTP/domain, backups and production hosting costs separately before launch. No paid signups, billing activation, provisioning or spending authorized by this decision.",
    "initialScale": {
      "maxUsers": 50,
      "interpretation": "Plan for up to50 registered pilot users unless user clarifies concurrent sessions; not an unlimited public userbase.",
      "growth": "User expects changing stack as users increase. Recommend keeping portable Postgres/schema/export/sync contracts and upgrading capacity at measured thresholds; migration only when cost/technical evidence warrants it. Do not promise a required rewrite at51users.",
      "costPolicy": "Zero development outlay now, fund unavoidable launch costs later."
    },
    "draftKey": "hisaabArchitectureDraft",
    "nextQuestion": "Available physical Android/iPhone test devices and access to Mac",
    "proposedStack": "Flutter/Dart + Drift encryptedSQLite + Supabase/Postgres with custom command sync",
    "dataProtectionDecision": "Protected records with server validation",
    "dataProtection": "Encrypt device/cloud storage and network connections; server may decrypt financial contents to validate atomic commands. Owners isolated; operations restricted/audited; not zero-knowledge E2EE. Root/server privileged access technically capable and must be controlled; client PIN and OAuth not substitutes for authorization.",
    "recoveryProposal": {
      "status": "Unapproved target, not an implemented guarantee",
      "recommendation": "For initial up-to50user pilot, target <=1hour of synchronized data at risk after a catastrophic server-data failure and restore service within24hours. Requires automated monitored independent backups at least hourly, separate avatar/file coverage, restore drills and deletion filtering. Costs/egress/scheduling must be verified before committing to method; dailyProbackups alone do not meet1hour.",
      "alternatives": [
        "Daily backups: about24hours of recent server data could require reconstruction; lowest operating complexity.",
        "Managed PITR: current Supabase docs say worst-caseRPO2minutes and7dayretention approx100USD/month add-on; basehosting/compute extra."
      ],
      "normalDurability": "RPO choice only concerns disaster recovery. Ordinary application interruption/retry must still preserve locallyconfirmed entries and avoid duplicates. Device journals can aid recovery but do not replace tested serverbackups.",
      "nextQuestion": "Which recovery target should the initial pilot meet?"
    },
    "recoveryDecision": "Hourly recovery target",
    "recoveryTimeObjective": "24hour service-restoration proposal was presented but not separately confirmed; keep proposed pending wholearchitectureapproval."
  }
}
```

---

## hisaabArchitectureDraft

```json
{
  "status": "Research-backed architecture proposal, not yet agreed as a whole; no application implementation performed",
  "budget": {
    "development": "0 new spending",
    "pilotUsers": 50,
    "pilotUserInterpretation": "registered users assumption",
    "launch": "Fund unavoidable fees and safe operations; no billing activation authorized"
  },
  "stackRecommendation": {
    "client": "Flutter/Dart for Android+iOS, modular feature UI with repository boundary",
    "reactiveUI": "Riverpod for dependency/state composition; durable financial data lives in SQLite, not provider persistence",
    "local": "Drift on encrypted SQLite native backend; current documented SQLite3MultipleCiphers route must pass native encryption/migration tests",
    "finance": "Checked integer minor units/BigInt calculations, bounded SQLite/Postgres int64 storage, string money transport, strict currency-aware decimal parsing",
    "server": "Supabase hosted Postgres/Auth/private Storage, thin command/sync API, narrowly privileged Postgres financial transactions; Edge Functions for auth-adjacent jobs/deletion/exports",
    "sync": "Custom durable outbox+idempotent command receipts+per-vault ordered change feed/cursor; Realtime only wakeup",
    "build": "Public repo standard GitHub Actions; macOS CI for iOS builds/simulators, hands-on iPhone validation still needed",
    "website": "Separate static responsive landing/demo, no financial operations in marketing app; no heavy fullstack web runtime required for landing",
    "versions": "Resolve compatible current stable SDK/plugin versions and pin/lock them when implementation is authorized; do not use experimental persistence as financial storage."
  },
  "clientComparison": [
    {
      "candidate": "Flutter+Drift",
      "assessment": "provisional fit leader: one custom UI/domain codebase, relational typed database/migrations and native exact bounded integers",
      "risk": "new toolchain and plugins, changing encryption integration, actual device validation still required"
    },
    {
      "candidate": "RN+Expo+SQLite",
      "assessment": "credible runner-up: integrated mobile services/cloud builds; relational local database",
      "risk": "JS precision boundary, native dev build for encryption, SQLite concurrent transaction/FK integration needs proof"
    },
    {
      "candidate": "Kotlin+Swift native",
      "assessment": "direct APIs and profiling",
      "risk": "two UIs and duplicated sync/domain behaviour cost for solo project"
    },
    {
      "candidate": "PWA",
      "assessment": "web distribution cost alternative",
      "risk": "would change approved native scope; storage/key/biometric/background differences; not chosen"
    }
  ],
  "backendComparison": [
    {
      "candidate": "Supabase/Postgres",
      "assessment": "best relational constraints/atomic commands/RLS/numeric OTP fit",
      "risk": "custom sync, SMTP+domain, backups/production funding"
    },
    {
      "candidate": "Appwrite",
      "assessment": "credible alternative, true transactions/numeric OTP/bundled pilot email",
      "risk": "custom sync, free pause, production backups/SMTP needs paid plan"
    },
    {
      "candidate": "Firestore",
      "assessment": "document persistence/transactions mature",
      "risk": "default documentLWW differs approved policy, transactions not offline, numeric emailOTP additional flow; server processor still required"
    },
    {
      "candidate": "Workers+D1/custom auth",
      "assessment": "capable SQL batch and free recovery",
      "risk": "highest custom consumer-auth/security/ops complexity"
    },
    {
      "candidate": "PowerSync",
      "assessment": "optional transport candidate",
      "risk": "50peakclients/2GBfree as research found isn't50registered capacity guarantee, extra production vendorcost, financial conflicts remain app responsibility; no v1 dependency proposed"
    }
  ],
  "domain": [
    "One vault per identity with fixed currency, owner,status,server revision; composite ownership constraints everywhere.",
    "People, money accounts, obligations with origin/direction/due dates, payments and allocation rows.",
    "Auditable financial journal/components; balanced postings internally for assets/liabilities/income/expense/openings/valuations; budgets use semantic personalcash-expense/refund components, not every outflow.",
    "Budget category/month limits and recurring defaults/overrides preserve past; unique per-user/month/category/threshold alert events.",
    "Durable command/inbox/receipt/change groups, revisions/tombstones, device cursors; private files handled separately.",
    "Corrections append compensating revisions/reversals and preserve history rather than destructively overwrite accepted records; projected balances are rebuildable."
  ],
  "writeFlow": [
    "User constructs validated command (ID, device, protocol, effective date, amounts as strings, target objects/revisions, explicit allocations/split consent).",
    "One local transaction saves command/outbox and provisional derived financial state. Saved locally means committed on device; cannot claim online acceptance.",
    "Authenticated commandAPI checks live account/session/ownership and validates content; client never assigns authoritative owner/balance.",
    "Short per-vault lock transaction handles idempotency hash, financial invariants, postings/allocations, revision and durable change-feed group together. Repeat same ID/hash returns same result; different payload conflict.",
    "Independent new operations preserve both. Stale semantic edits/payment allocation/budgetlimit conflicts retain incoming candidate and current accepted version, require review without changing requested allocation silently.",
    "Pull complete commit groups after durable cursor; apply incoming state, outbox acknowledgment and cursor atomically; replay remaining pending commands. Never use client wallclock as winner.",
    "Server cursors respect serialized per-vault commit order; raw SQL sequence IDs are not sufficient. Stale devices bootstrap consistent snapshot+watermark with pending commands retained; restored server uses resync epoch.",
    "Authoritative confirmed totals and local pending projection remain distinguishable. Reconciliation-required commands remain durable but are not half-posted as accepted journal entries."
  ],
  "conflictCase": "Two devices offline each receive600 against same1000 obligation. First accepted leaves400. Later candidate is retained for review, including actual600 receipt; no autoallocation or autogenerated200payable. User confirms400settlement+200owed-back, assigns elsewhere or corrects mistaken duplicate. Full operation posts once after explicit resolution; pending display labels prevent treating unmatched projection as confirmed.",
  "authSecurity": [
    "Managed6digit emailOTP explicit token template, Google/Apple supported OAuth with PKCE/verified redirects, secure SDK token storage and account linking proof.",
    "RLS owner policies plus private financial write tables and command-only mutation privileges; active vault/device/session checks every authorized path, including files.",
    "Optional PIN/biometric lock separate from serverauth and encrypted DB. Randomvault key protected by OSKeychain/Keystore; PIN never directly becomes DB encryption key. Physical compromise/offline bruteforce limits documented, native key flows require dedicated review.",
    "Biometric changes/reinstall/logout/sessionexpiry/unsynced data have explicit recovery paths; separate per-user db keys; no silent deletion of unsynced entries.",
    "Server-managed encryption and authorized server validation is recommendation, not E2EE; infrastructure privilegedaccess technically capable of decrypting. E2EE decision remains open and could change design.",
    "Private avatar access must not outlive revoked access via uncontrolled public/permanent bearer URLs; financial data excluded logs/diagnostics.",
    "Account deletion blocks current access before async purge. Backups, files, conflicts, payloads and serviceexports included <=30day bound; deletion register reapplied before a restored service can serve data."
  ],
  "notifications": "Local scheduling for offline reminders; sync definition and deterministic IDs. Foreground/resume/connectivity sync baseline. OSbackground tasks/push are best effort and do not authorize guaranteed instant remote cancellation on an offline device. Optional threshold alerts deduped by month/category/threshold; no global exactly-once notification delivery claim.",
  "recovery": "Daily managed backups imply up to aboutone day loss after database disaster; distinguish ordinary durability from disaster recovery. Propose explicitRPO/RTO choice and restore drill, independent encrypted offsite backups including files; optionallypaidPITR. Device retained journal helps but is not sole disaster-backup guarantee. Provider deletion retention confirmation needed.",
  "costFacts": [
    {
      "item": "Local tools and free dev backend",
      "cost": "0 with existing hardware/resources within limits",
      "caveat": "devtoolchain install not yet done; actual iPhone/Mac availability unknown"
    },
    {
      "item": "SupabaseFree",
      "cost": "0dev",
      "caveat": "500MBDB/1GBfiles/5GBegress, inactivepause; not publicSMTP/managed backups"
    },
    {
      "item": "SupabasePro",
      "cost": "from25USD/month",
      "caveat": "daily7dayDBbackups; excludes avatar objects and fine-grainedPITR"
    },
    {
      "item": "SMTP",
      "cost": "freequota possible",
      "caveat": "publicOTP needs customsender/domain; no promisezero if no existingdomain"
    },
    {
      "item": "Appleprogram",
      "cost": "normally99USD/year",
      "caveat": "regional/waiver/existingmembership variations"
    },
    {
      "item": "GooglePlay",
      "cost": "25USD one-time",
      "caveat": "existingaccount variations"
    },
    {
      "item": "PITR7days",
      "cost": "about100USD/month extra",
      "caveat": "only if selected; total costs may include compute/storage/tax; recoverystrategydecision pending"
    }
  ],
  "validationGates": [
    "Encryption real (including WAL/backups), wrongkey fails, biometric/key lifecycle/native device tests.",
    "All sharedDart/SQLgoldenfinancial fixtures and randomized invariants, integerparse/bounds/roundtrip.",
    "Kill/retry every local/servercommit boundary; no halfmovements or doubleposting; cursor paging, lostack/restore/long-offline test.",
    "Twooffline devices conflicts incl allocations/overpayments/deletion/budget updates; retained conflicts and clear totals.",
    "Cross-user authorization adversarialsuite and immediate revocation/deletionincludingfile paths; providerbackup erasure verification.",
    "OAuth/OTP actual external sending with rate limits, cancellation, accountlinking and revokeddevice tests.",
    "Backups+files restore drill; deletionregister prevents resurrection; explicitRPO/RTO approved.",
    "Releasebuild Android+iPhone accessibility, longhistory scrolling, localbudgetaggregations, battery/network latency; no framework performance claim without benchmark."
  ],
  "nextQuestion": "Server-readable validated records with controlled access vs device-only end-to-end encryption",
  "otherOpenDecisions": [
    "RPO/RTO and launchmonthly ceiling",
    "Testinghardware/Mac/iPhone availability",
    "Detailed local PIN key protection and offline recovery tradeoffs",
    "Final wholearchitecture endorsement then implementation authorization"
  ],
  "sources": [
    "https://docs.flutter.dev/app-architecture/design-patterns/offline-first",
    "https://drift.simonbinder.eu/platforms/encryption/",
    "https://docs.expo.dev/versions/latest/sdk/sqlite/",
    "https://www.sqlite.org/floatingpoint.html",
    "https://supabase.com/pricing",
    "https://supabase.com/docs/guides/auth/auth-email-passwordless.md",
    "https://supabase.com/docs/guides/auth/auth-smtp",
    "https://supabase.com/docs/guides/platform/backups.md",
    "https://supabase.com/docs/guides/auth/sessions.md",
    "https://firebase.google.com/docs/firestore/manage-data/enable-offline",
    "https://firebase.google.com/docs/firestore/manage-data/transactions",
    "https://appwrite.io/docs/products/databases/tablesdb/transactions",
    "https://developer.apple.com/programs/enroll/",
    "https://support.google.com/googleplay/android-developer/answer/6112435?hl=en",
    "https://docs.github.com/en/billing/concepts/product-billing/github-actions"
  ],
  "limitation": "Current canonicalPage connection remains forbidden; architecture proposals stored here pending reconcile, no app edits, installs, paidaccounts or provider resources created.",
  "dataProtectionStatus": "Server-readable protected records with server validation accepted by user",
  "recoveryProposal": {
    "status": "Hourly recovery-point target approved; specific mechanism and restore-time objective remain proposals",
    "recommendation": "For initial up-to50user pilot, target <=1hour of synchronized data at risk after a catastrophic server-data failure and restore service within24hours. Requires automated monitored independent backups at least hourly, separate avatar/file coverage, restore drills and deletion filtering. Costs/egress/scheduling must be verified before committing to method; dailyProbackups alone do not meet1hour.",
    "alternatives": [
      "Daily backups: about24hours of recent server data could require reconstruction; lowest operating complexity.",
      "Managed PITR: current Supabase docs say worst-caseRPO2minutes and7dayretention approx100USD/month add-on; basehosting/compute extra."
    ],
    "normalDurability": "RPO choice only concerns disaster recovery. Ordinary application interruption/retry must still preserve locallyconfirmed entries and avoid duplicates. Device journals can aid recovery but do not replace tested serverbackups.",
    "nextQuestion": "Which recovery target should the initial pilot meet?",
    "rpo": "<=1hour"
  },
  "backupDesignProposal": {
    "cadence": "Start with a separately operated backup runner every30minutes to leave completion/retry margin under60minute target; verify duration and successfulcompletionage.",
    "scheduler": "PublicGitHubActions useful for builds but scheduled jobs may delay/drop. Do not use as sole hourly recovery guarantee.",
    "storage": "Encrypt dumps before upload; independent private objectstorage under projectcontrol; keep keys separate; no publicrepo/artifacts. Include schema/data/roles and recovery configuration securely plus separate avatar-object/version manifest.",
    "monitor": "Measure recoverable snapshot/checkpoint age in verified completed off-site backups. A recent job completion can contain an older snapshot. Alert before60minuteRPO violation and escalate failed/delayed runs. No claimed24/7SLA; proposed24hourrestoretime still needs approval.",
    "deletion": "<=30day lifetime for backup objects/versions and contained logs. Persist deletionregister outside restorable snapshot, apply before restoredserviceaccess. Delete jobcredentials and sessions recovered fromoldbackup as appropriate.",
    "restore": "Isolatedrestore with exactmoney/history comparisons, idempotencyreceipts/cursor-resyncepoch, ownedfiles, revoked/deletedusersfiltered, thencontrolledcutover.",
    "limit": "Monitor/backup targets still require paidlaunchresources and tested cost; no resources provisioned."
  }
}
```

