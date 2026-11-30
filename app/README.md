# Hisaab working alpha

Flutter/Dart mobile application. [Canonical scope and progress](../docs/README.md).

This checkpoint provides real local account/person records, new lending/borrowing, full/partial payments, editable payment allocation and reviewed excess splits, income/expenses/transfers, history/reversals, hide amounts, and a separate fictional demo.

Records are stored in encrypted SQLite with a random key in platform-protected storage. The local alpha has no connected cloud sign-in, synchronization or backup. Bills/budgets/investment domain fixtures exist, but their complete product UI is a subsequent milestone. The app does not activate the pre-existing unreviewed custom crypto or incomplete sync scaffolds.

## Development

Use Flutter 3.50.1 / Dart 3.14.0 and compatible native SDKs. Windows is the current Android development host. Android minSdk is 24; the tested toolchain uses Android Studio JBR, Gradle 9.5.0 and NDK 28.2.13676358.

```powershell
flutter pub get
dart run build_runner build
flutter analyze
flutter test --concurrency=1
flutter run -d <device-id>
```

The existing task-local Flutter SDK is at ../Hisaab-feasibility/tools/flutter. It is ignored and not required as a repository-relative installation for other contributors.

Native integration (uses synthetic isolated temporary records and a separate secure-storage key):

```powershell
flutter test integration_test/local_alpha_native_test.dart -d <android-device-id>
```

Visual review images, rendered by actual Flutter widgets with the bundled fonts:

```powershell
flutter test tool/capture_ui_test.dart
```

These are desktop-rendered references, not physical-phone screenshots. They are saved under docs/assets/alpha-ui.

## Personal test build

```powershell
flutter build apk --debug
```

The development build uses application ID app.hisaab.hisaab.alpha and the label Hisaab Alpha. It uses development signing and is separate from a future production application. Release signing is deliberately unconfigured; do not publish a development key as the public release identity.

The first personal build is for synthetic/demo testing. Do not assume cloud recovery or use it as your only financial record. No store publishing, external hosting or paid service is required for this checkpoint.

## Assets and licences

Bricolage Grotesque is bundled from the official Google Fonts repository under the SIL Open Font License (assets/fonts/OFL.txt). The licence is registered in the in-app licence view. The Hisaab mark is a code/vector asset. Dependencies retain their respective licences.

## Evidence

[Alpha progress](../docs/delivery/alpha-progress.md), [feasibility index](../docs/feasibility/README.md), [acceptance criteria](../docs/product/acceptance.md). Test/source status must remain distinct from measured physical-device performance or validated hosted operations.
