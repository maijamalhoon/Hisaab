# Hisaab

**Your money. A clearer picture.**

A personal finance app for understanding what you have, what you owe and what comes next. Hisaab brings accounts, personal obligations, bills and category budgets together without accounting jargon.

> **Working Android alpha · 0.1.1**
>
> The first local checkpoint is usable. Cloud sign-in, synchronization and backup are not connected yet. Use fictional/test data; the complete product is still in development.

[**Get the Android alpha**](https://github.com/maijamalhoon/Hisaab/releases/tag/v0.1.1-alpha) · [Install & test](docs/delivery/alpha-testing.md) · [Product scope](docs/product/scope.md) · [Architecture](docs/architecture/system-design.md) · [Progress](docs/delivery/alpha-progress.md)

## A look inside

<table>
<tr>
<td><img src="docs/assets/alpha-ui/home.png" alt="Hisaab Home with fictional account and debt totals" width="240"></td>
<td><img src="docs/assets/alpha-ui/people.png" alt="Private people list with separate amounts owed in each direction" width="240"></td>
<td><img src="docs/assets/alpha-ui/money.png" alt="Bank, cash and savings accounts" width="240"></td>
</tr>
<tr><td align="center">Home</td><td align="center">People</td><td align="center">Money</td></tr>
</table>

Screens use fictional demo records. These are Flutter-rendered references; [the Android 8.1 screenshot](docs/assets/alpha-ui/android-api27-welcome.png) records a native launch.

## Available in this alpha

- Bank, cash, savings and investment account records with opening balances.
- Private people records, lending/borrowing and full or partial repayments.
- Editable payment allocation and explicit confirmation of excess-payment splits.
- Income, expenses, transfers, linked histories and reviewed reversals.
- Encrypted local storage, exact integer money calculations and hide-amounts privacy.
- A separate temporary demo, light/dark appearance and scalable text.
- Direct money-action selection, subtle transitions/save progress and optional touch feedback.

The full approved scope also includes one-time bills, monthly category budgets, refunds, manual investment valuations, reminders, export/restore, authentication and multi-device sync. Some domain rules already have tests; their complete interfaces and connected services are later checkpoints. [See the current feature status](docs/delivery/alpha-progress.md).

## Install on Android

Download the APK from [v0.1.1-alpha](https://github.com/maijamalhoon/Hisaab/releases/tag/v0.1.1-alpha), transfer/open it on your phone and follow Android's normal installation prompts. Start with **Explore a demo**. If you already have 0.1.0, install this as an update without uninstalling your existing alpha.

This development-signed build requires Android 7.0/API 24 or later and uses the separate application ID `app.hisaab.hisaab.alpha`. It is about 178 MB; this debug build does not represent production download size or performance. It has no cloud backup. Physical Redmi 6 validation remains pending.

[Installation and exact financial test scenarios →](docs/delivery/alpha-testing.md)

## Develop locally

The current client uses Flutter/Dart, Drift and SQLite3MultipleCiphers. PostgreSQL is the planned authoritative backend; the hosted service and sync integration are still being validated.

Tested toolchain: **Flutter 3.50.1 / Dart 3.14.0**, Windows, Android Studio JBR and NDK 28.2.13676358.

```shell
git clone https://github.com/maijamalhoon/Hisaab.git
cd Hisaab/app
flutter pub get
dart run build_runner build
flutter analyze
flutter test --concurrency=1
flutter run -d <device-id>
```

See [app setup](app/README.md) for native integration tests and build commands. Android is tested first; iOS scaffolding exists but has not been built or validated.

## Repository map

| Path | Contents |
| --- | --- |
| [app/](app/) | Working Flutter application and tests |
| [docs/](docs/README.md) | Canonical scope, decisions, architecture, research and acceptance criteria |
| [experiments/](experiments/README.md) | Focused feasibility scripts and preserved results |
| [supabase/](supabase/README.md) | Unapplied backend scaffold, awaiting dedicated validation |
| [Hisaab.html](Hisaab.html) | Original interactive design reference, preserved unchanged |

Local SDKs, caches, database files, credentials and signing material are excluded from Git. Installable APKs belong in **Releases**, not source commits.

## Verification and roadmap

The 0.1.1 source passed **26 desktop tests** and clean static analysis, including the simpler expense flow, accessible action/settings sheets and persisted feedback preference. The earlier 0.1.0 checkpoint passed an Android 8.1/API-27 native encrypted-persistence scenario, signature/install/startup checks. The owner also reported saving and reopening successfully on a Samsung S22 with 0.1.0. [Original build evidence](docs/feasibility/alpha-build-evidence.json) · [0.1.1 build evidence](docs/feasibility/alpha-0.1.1-build-evidence.json).

These checks do not establish physical-device performance, biometric key protection, cloud reliability or the approved hourly recovery target. [Remaining evidence](docs/feasibility/README.md).

An [independent implementation review](docs/delivery/repository-review-2026-12-01.md) reproduced the 26-test baseline and found nine additional failing client specifications plus backend integration/validation gaps. These remain unresolved; the review records coverage, reproductions and prioritized completion work.

The initial plan is personal use, then a gradual private-records pilot of up to 500 users on a zero starting budget. No store publication is planned now. Future Android/iOS public releases remain the target. [Delivery plan](docs/delivery/pilot-plan.md).

## Contribute and report problems

Read [CONTRIBUTING.md](CONTRIBUTING.md). For security issues use [SECURITY.md](SECURITY.md). Share reproducible steps using synthetic data; keep financial records, credentials and private backups out of public issues.

## Licence

[MIT](LICENSE) © 2026 Muhammad Jamal Yaqoob and Hisaab contributors. The code licence does not cover user financial records. Bundled fonts and dependencies retain their own licences; see [third-party notices](THIRD_PARTY_NOTICES.md).

