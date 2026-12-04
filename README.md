# Hisaab

**Your money. A clearer picture.**

A personal finance app for understanding what you have, what you owe and what comes next. Hisaab brings accounts, personal obligations, bills and category budgets together without accounting jargon.

> **Android testing alpha · 0.1.3**
>
> The local checkpoint adds finance workflows, authentication screens, reminders and encrypted portable backups. Email/Google setup and financial synchronization remain unfinished. Use test data; the complete product is still in development.

[**Get the Android alpha**](https://github.com/maijamalhoon/Hisaab/releases/tag/v0.1.3-alpha) · [Install & test](docs/delivery/alpha-testing.md) · [Product scope](docs/product/scope.md) · [Architecture](docs/architecture/system-design.md) · [Progress](docs/delivery/alpha-progress.md)

## Source under review: 0.2.0

The completion branch adds refunds/shared expenses, editing/archive with retained history, private profiles/photos and eight circular avatar choices, PIN/strong-biometric integration and the shared command/sync implementation. It also includes server validation, recovery/deletion tooling and expanded checks. These changes are **unreleased**; the download above remains the older 0.1.3 testing build.

Read the [screen/flow audit](docs/delivery/ui-ux-audit-2026-12-02.md), [current checkpoint](docs/delivery/alpha-progress.md), [architecture decision](docs/architecture/adr/0001-shared-command-engine.md) and [contributor workflow](CONTRIBUTING.md). Hosted authentication/sync, independent hourly recovery, physical-device security/reminders/accessibility and release acceptance still have open gates. A local test or draft PR is not evidence that those services are deployed.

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

The 0.1.3 checkpoint includes bills/payments, existing debts/due dates, monthly budgets/custom categories, investment values, balance corrections, saved appearance, monthly spending visuals, authentication screens, local reminders, encrypted backup/restore and readable exports. See [current progress and verification](docs/delivery/alpha-progress.md) for working, partial and untested functionality.

- Bank, cash, savings and investment account records with opening balances.
- Private people records, lending/borrowing and full or partial repayments.
- Editable payment allocation and explicit confirmation of excess-payment splits.
- Income, expenses, transfers, linked histories and reviewed reversals.
- Encrypted local storage, exact integer money calculations and hide-amounts privacy.
- A separate temporary demo, light/dark appearance and scalable text.
- Direct money-action selection, subtle transitions/save progress and optional touch feedback.

Refund/reimbursement interfaces, broader editing/archive, app PIN/biometrics, connected authentication, multi-device sync and verified recovery/deletion still require work. [See the complete feature status](docs/delivery/alpha-progress.md).

## Install on Android

Download the ARM64 development APK from [v0.1.3-alpha](https://github.com/maijamalhoon/Hisaab/releases/tag/v0.1.3-alpha). Open **Hisaab Review**, then **Open device alpha / demo**. Email sending is disabled until provider setup is complete; financial records currently save on the device.

This approximately 184 MB debug APK targets ARM64 phones such as Redmi 13 and requires Android 7.0/API 24 or later. It uses `app.hisaab.hisaab.alpha.review`, the same Review development certificate as the local 0.1.2 test build, and can update that installation. It is separate from the older **Hisaab Alpha** application and cannot migrate its records automatically. Preserve the older installation and its data. Production signing, lower-end performance and full recovery remain unfinished; this debug size is not a release-size measurement.

[Installation and exact financial test scenarios →](docs/delivery/alpha-testing.md)

## Develop locally

The client uses Flutter/Dart, Drift and SQLite3MultipleCiphers. One pure Dart command interpreter handles local writes, incoming replay and the compiled server engine. The earlier Supabase foundation is applied; the new canonical-sync migration and Edge handler remain pending hosted rollout. Direct client financial mutation stays denied. Vercel is selected for the landing page and APK downloads only; the finance application remains mobile.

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
| [supabase/](supabase/README.md) | Applied database migrations; financial sync incomplete |
| [Hisaab.html](Hisaab.html) | Original interactive design reference, preserved unchanged |

Local SDKs, caches, database files, credentials and signing material are excluded from Git. Installable APKs belong in **Releases**, not source commits.

## Verification and roadmap

The [repository review](docs/delivery/repository-review-2026-12-01.md) records unresolved financial/UI defects, inactive backend/sync blockers and the latest Supabase/Vercel scope clarification. Passing baseline tests does not cover those additional reproductions.

The 0.1.1 source passed **26 desktop tests** and clean static analysis, including the simpler expense flow, accessible action/settings sheets and persisted feedback preference. The earlier 0.1.0 checkpoint passed an Android 8.1/API-27 native encrypted-persistence scenario, signature/install/startup checks. The owner also reported saving and reopening successfully on a Samsung S22 with 0.1.0. [Original build evidence](docs/feasibility/alpha-build-evidence.json) · [0.1.1 build evidence](docs/feasibility/alpha-0.1.1-build-evidence.json).

These checks do not establish physical-device performance, biometric key protection, cloud reliability or the approved hourly recovery target. [Remaining evidence](docs/feasibility/README.md).

The initial plan is personal use, then an initial private-records pilot of up to 50 users on a zero starting budget, with paid capacity considered as usage grows. No store publication is planned now. Future Android/iOS public releases remain the target. [Delivery plan](docs/delivery/pilot-plan.md).

## Contribute and report problems

Read [CONTRIBUTING.md](CONTRIBUTING.md). For security issues use [SECURITY.md](SECURITY.md). Share reproducible steps using synthetic data; keep financial records, credentials and private backups out of public issues.

## Licence

[MIT](LICENSE) © 2026 Muhammad Jamal Yaqoob and Hisaab contributors. The code licence does not cover user financial records. Bundled fonts and dependencies retain their own licences; see [third-party notices](THIRD_PARTY_NOTICES.md).

