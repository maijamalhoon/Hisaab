# Hisaab working alpha

Flutter/Dart mobile application. [Canonical scope and progress](../docs/README.md).

The current 0.1.3 source provides local account/person records, lending/borrowing, full/partial payments, editable allocation and reviewed excess splits, income/expenses/transfers, histories/reversals, bills, opening debts, due dates, budgets/custom categories, investment values, balance corrections and saved appearance. It adds account-access screens, isolated per-user databases, real spending visuals, optional reminders, encrypted portable backups and readable HTML exports. The fictional demo stays separate.

Records use encrypted SQLite with a random key in platform-protected storage. Supabase database migrations are applied, but provider setup and financial sync remain deferred/incomplete. Portable backup means a manually saved encrypted file, not automated cloud recovery. Refund/reimbursement UI, broader editing/archive, app PIN/biometrics, recovery/deletion and remaining product scope need work. The app does not activate the pre-existing custom crypto or incomplete sync scaffolds. See [current verification and limits](../docs/delivery/alpha-progress.md).

## Development

Use Flutter 3.50.1 / Dart 3.14.0 and compatible native SDKs. Windows is the current Android development host. Android minSdk is 24; the project uses Gradle 9.5.0 and NDK 28.2.13676358. Toolchains and native-runtime results are recorded per build rather than assumed from earlier versions.

```powershell
flutter pub get
dart run build_runner build
flutter analyze
flutter test --concurrency=1
flutter run -d <device-id>
```

Use your installed Flutter SDK. Reviewers may use ignored task-local toolchains; those paths are machine-specific and are not required repository-relative installations for contributors.

Native integration (uses synthetic isolated temporary records and a separate secure-storage key):

```powershell
flutter test integration_test/local_alpha_native_test.dart -d <android-device-id>
```

Visual review images, rendered by actual Flutter widgets with the bundled fonts:

```powershell
flutter test tool/capture_ui_test.dart
flutter test tool/capture_finance_checkpoint_test.dart
flutter test tool/capture_account_reminders_test.dart
```

These are desktop-rendered references, not physical-phone screenshots. They are saved under docs/assets/alpha-ui, docs/assets/local-finance and docs/assets/account-reminders.

## Account-access preview configuration

Build-time `HISAAB_SUPABASE_URL` and `HISAAB_SUPABASE_PUBLISHABLE_KEY` enable the account gate. Only a public/publishable key belongs in a mobile build; never embed a service-role or secret key. Keep `HISAAB_EMAIL_OTP_READY=false` until email-code delivery is configured and tested. Keep `HISAAB_GOOGLE_READY=false` and `HISAAB_SYNC_READY=false` until their hosted checks pass. Without the URL/key the app opens its device-only alpha directly. Device-alpha records are not silently imported into a signed-in account.

The eight-digit email code matches the selected project's inspected setting. Protected session/PKCE persistence and exact callback matching are configured. This does not establish successful hosted login or multi-device synchronization.

## Portable backup and export

Settings → Backup & export creates an AES-256-GCM `.hisaab` file with a fresh random 256-bit recovery key and nonce. Save the key separately: neither a short app PIN nor email login can decrypt a lost-key backup. Restoration requires the same account identity, matching schema and an empty financial space. It previews counts/currency, rejects duplicates/changed pending operations, and commits atomically while retaining original operation IDs. Current backups include bounded private PNG profile/person photos; older schema-1 backups remain readable. Reminders must be explicitly re-enabled on the restored device. Restoration does not merge devices or establish the approved hourly service disaster-recovery guarantee.

Readable HTML export contains unencrypted names, balances and complete history; it requires confirmation and cannot restore the app. Native files use the system document picker without broad storage access. Core round-trip/rollback/crypto and UI flows are tested; native document-picker interaction still needs physical-device testing. [Picker API and platform support](https://pub.dev/packages/file_picker).

## Personal test build

When building on a machine without the previous alpha's signing key, use the separate review identity rather than asking users to uninstall the existing alpha:

```powershell
$env:HISAAB_REVIEW_BUILD = 'true'
flutter build apk --debug
```

This produces **Hisaab Review** (`app.hisaab.hisaab.alpha.review`) with its own empty local vault. It is for synthetic testing, not a migration or production release. Leave the existing alpha installed to preserve its records. Without this flag, debug builds retain the original `.alpha` identity and require its original certificate for an in-place upgrade.

```powershell
flutter build apk --debug
```

The development build uses application ID app.hisaab.hisaab.alpha and the label Hisaab Alpha. It uses development signing and is separate from a future production application. Release signing is configured through the four external HISAAB_KEYSTORE/HISAAB_KEY environment variables described below; a release build refuses missing signing material. Do not publish a development key as the public release identity.

The first personal build is for synthetic/demo testing. Do not assume cloud recovery or use it as your only financial record. No store publishing, external hosting or paid service is required for this checkpoint.

## Assets and licences

Bricolage Grotesque is bundled from the official Google Fonts repository under the SIL Open Font License (assets/fonts/OFL.txt). The licence is registered in the in-app licence view. The Hisaab mark is a code/vector asset. Dependencies retain their respective licences.

## Evidence

[Alpha progress](../docs/delivery/alpha-progress.md), [feasibility index](../docs/feasibility/README.md), [acceptance criteria](../docs/product/acceptance.md). Test/source status must remain distinct from measured physical-device performance or validated hosted operations.

## Moving to another Windows laptop

The 0.1.3 checkpoint is synchronized to GitHub with source, tests, documentation and pinned automated checks. Clone `https://github.com/maijamalhoon/Hisaab.git` and confirm the current commit against GitHub. The earlier local handoff at `artifacts/Hisaab-laptop-handoff-2026-12-01.zip` remains an independently restore-tested fallback for the pre-push working tree. It contains committed history, a tracked patch and new files, but excludes SDKs, caches, APKs, runtime databases, signing keys and credentials. Copy local handoffs off this laptop before retiring it.

After cloning the current GitHub source (or restoring the earlier handoff):

1. Install Git and Flutter/Android tools using the [official Flutter setup](https://docs.flutter.dev/install). Match the verified checkpoint: Flutter 3.50.1/Dart 3.14.0, Android SDK platform 36, NDK 28.2.13676358, JDK 25.0.5.1+2; Gradle 9.5 is supplied through the wrapper. The old task-local SDK contains machine-specific paths/junctions and should not be copied as a portable installation. Regenerate ignored `android/local.properties` with the new Flutter/Android SDK paths.
2. Recreate an external build-config JSON with `HISAAB_SUPABASE_URL`, `HISAAB_SUPABASE_PUBLISHABLE_KEY` and `HISAAB_EMAIL_OTP_READY=false`. The previous file is outside the repository at `../.review-tools/hisaab-build-config.json`. It contains public client configuration, not a service-role credential. Sign into the same Supabase/Vercel accounts; do not recreate the hosted database or replay applied migrations merely because the laptop changed. Reauthenticate local CLI tools when needed.
3. Privately transfer the existing Review signing keystore from `%USERPROFILE%\.android\debug.keystore` to preserve update compatibility, checking its certificate before use. Do not overwrite a new laptop's unrelated keystore without preserving it; configure a separate keystore path if necessary. The expected Review SHA-256 certificate is `606b3d457b51eeec3c667ccdc3c53ba10b77ecb18ad9cca446e5cee6ed88c5b0`. Keep keys outside Git/source archives and use an encrypted transfer/backup. Production signing material must be transferred separately from the development keystore. [Android signing and update requirements](https://developer.android.com/studio/publish/app-signing).
4. From `app/`, run `flutter doctor -v`, `flutter pub get`, `flutter analyze`, and `flutter test --concurrency=1`. Set `HISAAB_REVIEW_BUILD=true`, then build with `flutter build apk --debug --target lib/main.dart --target-platform android-arm64 --dart-define-from-file=<external-config-file>`. Verify the application ID/certificate before updating the existing Review install. Do not uninstall or clear phone data to bypass a signing mismatch.

The development source and the phone's financial data are separate. Git/source handoffs do not contain platform-protected phone keys or financial records. Keep manual financial backups and recovery keys separately; laptop replacement does not itself migrate or erase the phone's app data. Resume work from `docs/README.md`, `docs/delivery/alpha-progress.md`, `docs/decisions.md` and the version-specific checkpoint evidence.


## Production-mode build and signing

Use a separately protected keystore and set `HISAAB_KEYSTORE_PATH`, `HISAAB_KEY_ALIAS`, `HISAAB_KEYSTORE_PASSWORD`, and `HISAAB_KEY_PASSWORD` in the build environment. Keep the keystore/passwords outside the checkout and out of ordinary PR checks. Preserve an encrypted offline copy so future updates retain the same certificate.

```shell
flutter build apk --release
```

The default release command builds a universal APK with complete Flutter/native libraries for each supported ABI. Inspect every packaged ABI, application ID, version and signing certificate before distribution. A `--target-platform` argument alone can leave dependency libraries for extra ABIs whose Flutter runtime is absent; never infer compatibility solely from the command or the APK's advertised ABI list. Optional `--split-per-abi` delivery requires verifying each individual APK and a clear compatible download path.

On the pinned Flutter toolchain, retain the normal pub/tooling refresh when switching from tests/debug to release. `--no-pub` can leave a debug-generated plugin registrant that references the dev-only integration-test plugin; do not hand-edit or commit `GeneratedPluginRegistrant.java` to work around it.

Build flags `HISAAB_EMAIL_OTP_READY`, `HISAAB_GOOGLE_READY`, and `HISAAB_SYNC_READY` default to false. Enable each only after its hosted integration gate. Public Supabase client configuration is distinct from server/operator secrets. App schema 2 and the shared command protocol are documented in [ADR 0001](../docs/architecture/adr/0001-shared-command-engine.md).


Verify a universal release before distribution:

```shell
python tool/verify_android_apk.py build/app/outputs/flutter-apk/app-release.apk --sdk <android-sdk> --certificate-sha256 <expected-certificate>
```

The guard checks exact package/version, non-debuggable mode, approved minimum SDK, a valid signature and complete Flutter/encrypted-SQLite libraries for every advertised ABI. Ordinary GitHub checks build/inspect with an ephemeral test-only key; those APKs are never published and cannot replace production signing. Actual phone compatibility/performance still requires device acceptance.
