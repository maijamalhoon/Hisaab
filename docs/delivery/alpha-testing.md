# Personal alpha installation and test guide

This guide is for the first **local working checkpoint**, not the complete product or a public release. APK/build verification is recorded in [alpha progress](alpha-progress.md).

The application is called **Hisaab Alpha**, version 0.1.0. The debug application ID is `app.hisaab.hisaab.alpha`, separate from a future production installation. It requires Android 7.0/API 24 or later. Actual Redmi 6 testing is still required; desktop and emulator results cannot establish MIUI behaviour or phone performance.

## Install

1. Copy `artifacts/Hisaab-Alpha-0.1.0-debug.apk` from the project folder to the phone, for example through USB file transfer.
2. Open the APK in the phone's file manager. If Android requests installation permission, grant it only to the app used to open this APK and follow the device's normal prompts. Do not broadly disable device protection.
3. Open **Hisaab Alpha**. Start with **Explore a demo**. These records are fictional, live separately in memory, and disappear when the demo closes.
4. Leave the demo and choose **Start on this device** to test your own empty space. Select one currency before creating financial records.

Use synthetic/test data for now. Cloud sign-in, synchronization, account recovery and cloud backup are not connected. This alpha should not be your only financial record.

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

The full approved scope is unchanged. Subsequent checkpoints add the remaining bills/budgets/refunds/investment UI, export/restore and other local workflows, then identity/app lock/server validation/multi-device synchronization/recovery/deletion and operational pilot checks. See [the full scope](../product/scope.md) and [execution progress](alpha-progress.md).
