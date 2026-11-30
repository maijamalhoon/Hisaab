# Acceptance criteria

Status: approved product outcomes, reconciled through 2026-11-30. All unimplemented gates remain pending. A focused experiment satisfies only its declared subset.

These are approved target outcomes for the [product scope](scope.md). They are acceptance requirements, not a claim that the product or tests already exist. Current evidence is tracked in [feasibility status](../feasibility/README.md). Android applies to the initial direct-install pilot; equivalent iOS validation is required before the later iOS release.

## Financial acceptance scenarios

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
| F10 | Outstanding 1,000; enter payment 1,200. | For a 1,000 receivable and actual receipt 1,200, offer an explicit review: settle 1,000 and create a 200 payable owed back. On confirmation bank increases 1,200 once, the receivable closes and net worth is unchanged. Allow correction/cancel. Mirror an outgoing overpayment with an excess receivable. Reverse all linked effects together. |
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

## Amounts, dates and history

- Accept finite positive amounts for ordinary entries, zero for an explicitly entered opening balance/value, and negative balances only where the account meaning permits them. Reject nonfinite values, unsupported precision and out-of-range values with a field message.

- Parse supported separators completely. If the chosen locale supports 1,000, treat it as one thousand; otherwise explain the invalid format. Never parse it as 1. Reject 123abc and 1e309. With a two-decimal currency, do not silently turn 1.005 into 1.00.

- Show an unambiguous currency code where needed. Full detail, review and export retain precise values; compact dashboard labels cannot change calculations.

- A chosen currency applies consistently to every account and obligation. Once financial records exist, first release does not allow a currency change that merely relabels the existing values.

- Due dates can be absent. No due date is not overdue. Future due dates never post a payment. Recorded money movements use an actual effective date; future expected movement remains separate.

- Backdated corrections update affected histories consistently. An event before an account’s opening date must explain the mismatch and ask the user to correct the dates or opening balance.

- Date-only obligations do not move to a different calendar day when time zone changes. Reminder time is explicit; overdue status follows the chosen local day. Same-day and same-time history has stable ordering.

- Duplicate taps, retries, reconnection and relaunch never create a second copy of the same confirmed entry.

## First use and authentication

- Landing shows the app’s real purpose, an honest fictional example, a clear start action, sign-in access and source link. It makes no unverified security, popularity or financial-outcome claim.

- Sample data stays clearly separate from personal data. Leaving a demo requires no data deletion, and no sample transaction appears in a new personal account.

- Email verification supports typing, paste and available autofill. A complete code submits once, announces progress, and prevents duplicate verification. Invalid, expired and superseded codes give a recoverable message.

- A user can change a mistyped email, resend within explained limits, cancel Google sign-in and retry without losing entered setup details. Resend does not create a second account.

- Returning through a different supported sign-in method never silently creates or merges a financial vault. Any linking requires proof of control of the existing account.

- After authentication, a user can add an account or existing obligation without completing a profile designer or enabling notifications.

- Random avatar assignment works automatically. User can edit avatar, display name and photo later, remove a selected photo, and use the app after denying photo access.

- App lock is optional with an explicit skip, six digits suggested, a four-digit choice and supported biometrics. Retry limits, unsupported devices, cancellation, forgotten PIN and recovery need clear routes. Synced records must not be silently erased; recovering unsynced records requires a surviving valid key. Native policy is a technical validation item.

- Sign out, session expiry and switching users cannot reveal another user’s data or upload it into the new user’s account. Recovery and email changes require fresh identity checks. Future iOS login options must satisfy the applicable platform requirements before iOS release.

## Reliability and data ownership

- Saved on device and saved online are distinguishable promises. A confirmed local save survives closing and reopening; a remote save is not claimed before it is confirmed. A failed save retains the draft and gives a retry path.

- An already signed-in user can view previously saved data and record normal money entries offline. First sign-in, account recovery and actions requiring online confirmation explain why a connection is needed.

- Independent records created on different devices both remain after reconnecting. Conflicting edits to the same financial record trigger an understandable review rather than silent replacement.

- A reconnect, app update, interrupted save or service outage cannot lose a confirmed entry or leave only half of a transfer/payment recorded. The eventual test method will be specified during architecture.

- Export includes people, accounts, obligations, payments, adjustments, dates, currency and valuation history. A restorable backup reproduces exact balances and relations; a human-readable export is understandable without Hisaab.

- Prototype migration previews counts, dates, amounts and assumptions before confirmation. Existing balances are preserved; disconnected old entries are not replayed as fresh money movement. The original backup remains available, and importing the same backup twice is detected.

- Archiving preserves history and open obligations. Permanent account deletion is separately named, confirmed, accessible in-app and explains what happens to cloud records, device copies and retained backups. Approved deletion policy: revoke service access immediately and remove service-held data and backups within at most 30 days. This includes files/conflicts/payloads; verify the implemented provider lifecycle before admitting users. Offline-device/export limitations must be stated accurately.

## Reminders, insights and privacy

- Due dates and reminders are optional and separate. A user can choose time, snooze, reschedule or disable a reminder without changing the financial record. After a payment/reversal/deletion is known on a device, reconcile its scheduled reminders. Test cancellation on that device and after another device synchronizes; do not promise instantaneous cancellation on a disconnected device.

- Notification permission is requested when a user enables a reminder. Denial leaves in-app due items usable. Reminder taps open the relevant detail after any required unlock.

- Default lock-screen content contains no person name or amount. Detailed previews require an explicit preference. Notification delivery is subject to device settings; Hisaab never marks a debt paid because a notification was acted on or dismissed.

- First release sends no automatic message, invitation or debt reminder to another person. New people require no account, phone number or contacts permission.

- Optional sounds/haptics respect system settings and can be disabled. One distinctive gentle sound can be offered where supported; sound is never the sole feedback for success or failure.

- Insights show their input and period: outstanding due amounts, recorded payments, or old valuation dates. Sparse data produces a helpful empty state. No fabricated trend, credit-like score, investment instruction or unsupported safe-to-spend claim.

- Hide amounts covers totals, rows, chart labels and sensitive chart proportions. Intentional reveal/edit is explicit. Background previews and locked screens follow the promised privacy setting.

- No financial record, note, contact name or photo appears in public logs, example data or diagnostics. Any optional usage research uses explicit consent and excludes sensitive record contents.

## Usability and accessibility release gates

The targets below are approved early-pilot targets, not measured outcomes or industry benchmarks. Recruit 10 adults who actually manage informal debts and at least two money accounts, including users who rely on accessibility features. If a smaller pilot is necessary, report exact counts instead of presenting the results as population estimates.

| Gate | Required evidence |
| --- | --- |
| Comprehension | At least 8 of 10 correctly explain Bank & cash, You are owed, You owe and Net worth, including why a new loan does not increase wealth. |
| Core tasks | At least 9 of 10 independently create a loan, record a partial receipt and transfer between owned accounts without facilitator correction. |
| First value | Median time to one useful saved account/debt is at most two minutes after successful authentication, excluding external email delivery. |
| Repeat entry | Median repeat loan/payment entry is under 30 seconds, with amount/account/direction correct. |
| Mistake recovery | All financial scenario checks pass, and all pilot users can find how to correct or reverse a mistaken payment after a short task prompt. |
| Accessibility | Core flows work with screen reader, keyboard where applicable, 200% text, reduced motion and colour-independent cues; applicable WCAG 2.2 AA checks pass. Mobile targets aim for the platform’s recommended touch size. |
| Screen coverage | Validate smallest supported phone, long names, large/negative amounts, long histories, offline/empty/loading/error states, light/dark themes and keyboard-open forms. No essential value/action is clipped. |
| Responsiveness | Target: visible local feedback within 100 ms and normal local save acknowledgment within 500 ms on Redmi 6. Measure release builds with a declared dataset; record actual OS/ABI/device configuration before setting the support matrix. |
| Release blockers | No unresolved issue causing incorrect totals, data loss, duplicate movements, cross-user exposure or inability to finish a core accessible flow. |
| Operational trust | Successful recovery/restore exercise, tested support contact, honest privacy notice and clear availability/source/setup information before public release. |

Retest changed journeys after pilot issues are fixed. Behavioural success matters more than a particular number of charts, animations or daily visits. A larger longitudinal study would be needed to support claims about retention or better financial outcomes.

## Bills, categories and budgets

| ID | Scenario | Required result |
| --- | --- | --- |
| B01 | Bank 10,000; incur a 1,000 one-time Food bill | Cash remains 10,000; payable 1,000; net worth 9,000; Food budget spending remains zero |
| B02 | Pay 400 of B01 in November, 600 in December | Bank ultimately 9,000; bill closes; Food spending 400 in November and 600 in December; settlement does not reduce net worth a second time |
| B03 | Food limit 1,000; actual spending 1,100 | Save succeeds; show 100 over; no payment block |
| B04 | Food limit repeats into a new calendar month | Same configured limit, fresh month's spending, no unused/overspent rollover, earlier history preserved; no financial movement at rollover |
| B05 | Purchase in November, merchant refund 200 received December | Reduce original category's December spending by 200; preserve original purchase date; not earned income; category net spending may be negative |
| B06 | Spend 1,200 including 800 recoverable from A; later receive 800 | Own-category spending 400; receivable created/settled correctly; no second budget credit upon reimbursement |
| B07 | Expense November 30, another December 1, synchronize December 3 | Each stays in its effective calendar month, regardless of sync time/time-zone travel |
| B08 | Change a limit for this month only vs this and future months | Apply chosen scope exactly; earlier limits preserved; conflicting device edits reviewed |
| B09 | Rename/archive a category | History, linked transactions and earlier budget results retained; uncategorized spending stays visible |
| B10 | Set up a budget midmonth | Include already recorded spending, no silent proration |
| B11 | One expense crosses both 80% and 100%; refund then recross | Optional higher warning once; no repeated threshold warning from retry/refund/sync in that category/month |
| B12 | Explicitly recategorize an old expense; later change a bill default category | Expense updates its actual historical month; changing bill default leaves previous payment classifications intact |
| B13 | Transfer, loan principal, investment contribution/value change or unexplained balance correction | No ordinary category spending/income invented; all account/net-worth effects remain accurate |
| B14 | Spend from bank and cash in the same category | Combine exactly once under the same category limit; no account-specific duplicate budget |

## Synchronization and technical integrity

| ID | Evidence required |
| --- | --- |
| S01 | Local projection + operation + outbox commit atomically; injected failures and process termination cannot leave a confirmed half-entry |
| S02 | Duplicate tap/retry/lost acknowledgment posts one accepted operation; same ID with altered payload fails safely |
| S03 | Independent offline entries on two devices both remain after reconnect |
| S04 | Two 600 receipts against 1,000 preserve the second intent for explicit review; confirmed 400 + 200 split posts full movement once |
| S05 | Stale edits retain candidate and accepted version; no client clock wins silently |
| S06 | Change-feed pagination cannot skip late commits or split atomic groups; snapshot bootstrap retains pending operations |
| S07 | Money above JavaScript safe-integer range round-trips exactly within supported bounds; malformed/overflow/extra-precision input is rejected |
| S08 | Cross-user read/write/sync/file/export attempts fail; client cannot bypass commands through direct table mutation |
| S09 | Sign-out/account switch/session expiry preserves sealed unsynced intent without exposing or uploading it to another user |
| S10 | Signed APK in-place update, schema migration and interrupted upgrade preserve account keys/history/pending operations |
| S11 | Restore an independent encrypted backup into an empty environment, compare exact financial history, files and receipts, apply deletion/revocation register before access |
| S12 | Actual recoverable checkpoint stays within approved one-hour disaster RPO; monitor checkpoint age rather than job timestamps; no claim of passed until demonstrated |
| S13 | Wrong-key encrypted-database reads fail; protected WAL/temporary/backup paths and native app-lock lifecycle work on supported devices |
| S14 | Real numeric OTP, paste/autofill, expired/resend/replayed codes, OAuth cancellation/linking and rate limits work under the chosen free service |
| S15 | Service deletion immediately blocks current access and meets 30-day data/backup ceiling, without resurrection after restore |

## Pilot and later platform gates

Use the approved 10-person task-based study above when expanding beyond personal testing. It has not been conducted. Record exact denominators and dataset/device conditions; do not invent success rates.

The Redmi 6 Android release build must pass correctness, persistence, accessibility, input/save responsiveness, memory and signed-upgrade tests before the direct-install audience expands. Future iOS release needs its own build, real-device key/biometric/notification/accessibility and financial-flow validation. Maintaining compatible code is not evidence that iOS tests passed.

No unresolved incorrect total, lost/duplicate money movement, cross-user exposure or inaccessible core task is acceptable. A zero-cost infrastructure candidate does not waive these criteria.

