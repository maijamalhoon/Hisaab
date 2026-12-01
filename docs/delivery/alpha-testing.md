# Personal alpha installation and test guide

This guide is for a **local working alpha**, not the complete product or a production release. APK/build verification is recorded in [alpha progress](alpha-progress.md).

## Current 0.1.3 Redmi 13 checkpoint

The ARM64 development build is named `Hisaab-Review-0.1.3-arm64-debug.apk`. It updates **Hisaab Review** with the same application ID/certificate; keep the earlier app installed and do not clear its data. The build uses the authorized Supabase URL/public key, with email sending gated off because provider settings are explicitly deferred. Choose **Open device alpha / demo** to reach the existing device records or fictional demo.

Check these new tasks alongside the financial scenarios below:

- Home: tap a monthly-spending category; compare against actual recorded expenses/paid bills. Transfers and loan principal must not inflate spending. Hide amounts should also hide chart proportions.
- An open personal debt or bill → Reminder: choose a future time and allow Android's notification permission if prompted. Default text should conceal names/amounts. Try rescheduling, sound preference, partial settlement and full settlement cancellation. Delivery is inexact and can be delayed by Android/Xiaomi battery controls; real delivery remains to be validated.
- Settings → Backup & export → Save backup: save the recovery key separately, acknowledge it, then save the `.hisaab` file using Android's document picker. Cancelling a picker must not show success.
- Readable export: confirm that the file is unencrypted, save/open the HTML and compare balances/history. Keep it private.
- Restore backup: select the file and enter its key. A wrong key must give a visible error; importing into an occupied space must keep existing data. Full restore is allowed only into an empty financial space with matching ownership/schema. **Do not clear current app data to test this.** Use an isolated test installation/device later.
- Close/reopen, switch themes and try large text. Note any overflow, confusing labels or delayed actions. Financial records still save locally; no successful online sync is implied.

PIN/fingerprint/face unlock, budget notification thresholds, full financial synchronization and provider configuration are not included as working features. The complete UI/UX remains in development. [Current checks and limits](alpha-progress.md).

## Earlier 0.1.2 review checkpoint

The current source adds bills, budgets, opening personal debts, optional due dates, manual investment values, balance corrections and saved appearance. The local **Hisaab Review 0.1.2** development APK is built and its manifest/signature verify: `artifacts/Hisaab-Review-0.1.2-debug.apk` (about 178 MB). Copy it to the phone, open it in the file manager and follow Android's normal installation prompts. Open **Hisaab Review**, explore the fictional demo, then start an empty device space with synthetic records. The public 0.1.1 prerelease below does **not** include these additions. [0.1.2 verification and checksum](../feasibility/local-finance-checkpoint.json).

The separate **Hisaab Review** identity (`app.hisaab.hisaab.alpha.review`) starts an empty local vault and leaves **Hisaab Alpha** installed. Keep the old installation and its records; portable migration/recovery is not complete. Use synthetic test data in Review.

The owner's current phone is **Redmi 13**. After receiving the APK and manual checklist, they reported **“all working.”** This is owner-reported smoke feedback; exact OS/variant/ABI, timings, independent native security, formal accessibility and recovery remain unmeasured. Repeat affected tasks after subsequent changes. Redmi 6 remains an older-device target rather than an assumed connected phone.

Once a verified review APK is available, check these connected flows as well as the loan scenario below:

- Money → Bills: create a categorized bill, pay part, check the remaining balance and current-month spending, close/reopen, then pay the rest. Creating an unpaid bill must not move cash. Each actual payment reduces cash once and counts in the month received by the payee.
- People → a person → Add existing debt: record each direction separately. Account balances must stay unchanged.
- Money → Budgets: set a category limit, record spending, change only this month's limit and navigate to next month. Spending starts fresh without rollover; a month-only override must not overwrite the ongoing limit.
- Investment account → Update value: review the total and change, save, and check valuation date/history. This must not create income or category spending.
- Other account → Correct balance: explain the correction and review its exact change before saving. It remains in history and does not become spending/income.
- Repeat at large text size and with device light/dark appearance. Report phone model, Android version, app version and the task that failed. Desktop checks are not physical-device validation.

## Published 0.1.1 alpha

The application is called **Hisaab Alpha**, version 0.1.1. The debug application ID is `app.hisaab.hisaab.alpha`, separate from a future production installation. It requires Android 7.0/API 24 or later. The owner reported save/reopen success for 0.1.0 on Samsung S22; 0.1.1 needs a fresh phone walkthrough. Actual Redmi 6 testing is still required; desktop and emulator results cannot establish MIUI behaviour or phone performance.

## Install

1. Download `Hisaab-Alpha-0.1.1-debug.apk` from the [GitHub prerelease](https://github.com/maijamalhoon/Hisaab/releases/tag/v0.1.1-alpha), or copy it from the project's `artifacts/` folder to the phone.
2. Open the APK in the phone's file manager. If Android requests installation permission, grant it only to the app used to open this APK and follow the device's normal prompts. Do not broadly disable device protection.
3. Open **Hisaab Alpha**. Start with **Explore a demo**. These records are fictional, live separately in memory, and disappear when the demo closes.
4. Leave the demo and choose **Start on this device** to test your own empty space. Select one currency before creating financial records.

Use synthetic/test data for now. Cloud sign-in, synchronization, account recovery and cloud backup are not connected. This alpha should not be your only financial record.

For an existing alpha, install **over** the old version. Do not uninstall or clear its storage to update. The application identity, database path/key identifier and database schema are unchanged in 0.1.1. Check the saved account balances and history immediately after updating, then close/reopen again; signed-upgrade retention on a physical S22 is not yet verified.

## Try the simpler recording flow

Tap **+ → Spent**, enter an amount, choose the account/category and review/record. The extra Record money menu and transaction-type dropdown are gone. Earned, Moved and the four lending/payment actions use the same direct chooser. Account/person setup is available at its bottom; the form also allows changing the action without losing the amount draft.

Try the action press feedback and Home/People/Money transitions. Use **Your space → Touch feedback** to switch gentle haptics off; the setting should survive reopening. Motion should follow the phone's reduced-animation preference. Evaluate whether choices are understandable without explanation, especially lending versus repayment; passing automated checks does not establish that the flow is intuitive.

## Core test: account → person → loan → payment

Use PKR for this example:

| Action | Where | Expected result |
| --- | --- | --- |
| Add Bank with opening balance 10,000 | Money → Add account | Bank/cash and net worth both 10,000 |
| Add Ahsaan | People → Add person | Person exists without a transaction or invitation |
| Lend Ahsaan 2,000 from Bank | Person → New loan → Review → Record | Bank 8,000; owed to you 2,000; net worth 10,000 |
| Receive 500 into Bank | Person → Receive payment → Review → Record | Bank 8,500; owed to you 1,500; net worth 10,000 |
| Close the app fully and reopen it | Android app lifecycle | Same person, balance, debt and history remain |

Check Home, Money/account history and People/person history. Every view must describe the same movement; receiving loan principal is not earned income.

## Excess payment and reversal

Continue the example: receive 1,700 against the remaining 1,500. The review must explicitly offer 1,500 settlement plus 200 you owe back. Cancel/edit must not change records. Confirming must increase Bank by 1,700 exactly once: Bank 10,200; receivable closed; payable 200; net worth 10,000.

Open that payment in history and choose Reverse entry. Review the action. It should restore Bank 8,500 and the original 1,500 receivable, remove the active effect of the 200 excess obligation and retain understandable reversal history.

## Other checks

- Create two same-direction loans; review the oldest-first suggestion and edit per-loan allocations before recording a payment.
- Record borrowing and repayment as well as lending/receipts; opposite directions remain separate.
- Add a cash account and transfer between accounts. Combined wealth must not increase and no expense is invented.
- Record an ordinary income/expense with an actual date and account. Invalid amounts must show an explanation and preserve the draft.
- Type a draft, close it and choose Keep editing. The text must remain; no transaction should have posted.
- Hide amounts. Check totals, rows, account/person history and chart masking; the preference should survive restart. Intentionally opening an amount-entry/review flow permits verification of that amount.
- Search/filter people. Test long names, large/negative bank balances, light/dark device appearance and larger accessibility text.

Avoid uninstalling between alpha updates if you want to retain local test records. A future production installation is a separate application identity and will need an explicit reviewed migration/export route.

## What comes next

The full approved scope is unchanged. Bills/budgets/investment UI are connected in the newer local source described above. Remaining work includes refunds/reimbursements, export/restore, broader editing/archive and other local workflows, then identity/app lock/server validation/multi-device synchronization/recovery/deletion and operational pilot checks. See [the full scope](../product/scope.md) and [execution progress](alpha-progress.md).
