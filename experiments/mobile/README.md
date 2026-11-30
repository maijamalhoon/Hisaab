# Encrypted persistence feasibility

Updated 2026-12-01 (Asia/Karachi). Synthetic Flutter/Drift experiment, continuing the existing harness. This is not the Hisaab product UI or a production vault.

## Desktop evidence

**9 Flutter tests passed**: four report checks plus eight further integrity cases. Exit 0; final output: `00:32 +9: All tests passed!`. Flutter 3.50.1, Dart 3.14.0, Windows x64; locked Drift 2.35.4 / sqlite3 3.9.2. Actual cipher probe: chacha20.

| Case | Observed result |
| --- | --- |
| Encrypted open/exact integer | 9007199254740993 minor units round-tripped as BigInt; WAL active |
| Wrong-key denial | Actual schema read rejected; strengthened criterion requires NOTADB code 26 |
| Atomic projection/outbox | Failure rolled both back; valid movement committed both |
| Basic migration | Encrypted v1 to v2 retained data |
| Database/live WAL inspection | Nonempty files lacked synthetic sentinel and plaintext SQLite header; FULL synchronous/FK enabled |
| No-key/wrong-key controls | Both NOTADB; correct key still worked |
| Idempotent retry | One balance change/outbox row; changed delta under same ID rejected |
| int64 bounds | Positive/negative overflow left balance/outbox unchanged |
| Failed migration/retry | Failed schema/data changes rolled back; retry retained pending intent |
| Encrypted online backup | Exact balance/pending ID restored; unkeyed read rejected |
| Process killed before commit | Real separate process terminated with open transaction; original balance/no outbox recovered |
| Process killed after commit | Terminated before graceful close; committed balance/one outbox retained |

Backup uses a synthetic same-key destination, not independent portable recovery protection or off-site recovery. Sentinel scans are negative controls, not a cryptographic audit. Hexkey is high-entropy synthetic input, not a claim of raw-key/KDF bypass.

## Reproduce

From this directory:

```powershell
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
$env:HISAAB_DART = (Resolve-Path '../../Hisaab-feasibility/tools/flutter/bin/cache/dart-sdk/bin/dart.exe').Path
& ../../Hisaab-feasibility/tools/flutter/bin/flutter.bat pub get
& ../../Hisaab-feasibility/tools/flutter/bin/flutter.bat test --reporter expanded --concurrency=1
```

Process tests require HISAAB_DART. Tests use fresh temporary directories and synthetic keys; no user vault is opened. Completed PostgreSQL/software-envelope experiments were not repeated.

## Android build

No successful build yet. Default NDK 28.2.13676358 has an incomplete installer and no source.properties. App-only override to installed NDK 27.1.12297006 failed later because transitive jni still requires the default version. The ineffective override is retired. SDK-manager now delegates to a newer Android CLI; the legacy install argument returned package-not-found messages despite exit 0. The required NDK was not installed. No existing SDK directory was deleted. Continue using the new CLI's documented SDK installation syntax rather than treating exit 0 as success.

A headless API-36 x86_64 emulator booted and reached ADB, then was stopped to reduce build-time memory pressure. No APK, native database, Keystore or biometric result is claimed. No Redmi 6 is connected.

Integration entry: integration_test/feasibility_android_test.dart. Its Keystore probe uses an unrestricted AES key; local_auth only queries capabilities. These probes cannot prove biometric-gated key access. Debug signing is test-only.

## Engineering changes

Added checked int64 bounds and intent-aware operation identity in the local transaction; increment account revision with its balance. Explicit cipher/FULL synchronous and real decryption before journal setup. Wrong-key errors require the expected SQLite code. Added backup/file/migration/process cases. Removed generated counter test referring to a nonexistent widget. Updated Material UI import.

Desktop results do not validate Android/iOS encryption, physical power loss, native keys/PIN resistance, mobile performance, full financial rules, hosted sync or hourly recovery.

## Next visible milestone

Resolve the Android build, then prepare a labelled sample-data preview: Home, People, Money and one transaction flow for Redmi 6 review. Hosting/recovery work can continue separately. This preview is not production authentication or a promise of safe real-money use.

Sources: [Drift encryption](https://drift.simonbinder.eu/platforms/encryption/), [sqlite3 API](https://pub.dev/packages/sqlite3), [SQLite backup](https://www.sqlite.org/backup.html). [Canonical docs](../../docs/README.md).
