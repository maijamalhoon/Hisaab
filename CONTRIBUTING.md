# Contributing to Hisaab

Start with the [documentation index](docs/README.md), [approved scope](docs/product/scope.md) and [current checkpoint](docs/delivery/alpha-progress.md). Keep product decisions and technical evidence in the repository.

## Architecture and development

Read [ADR 0001](docs/architecture/adr/0001-shared-command-engine.md) before changing financial writes or synchronization. Domain code stays independent of Flutter, storage and network adapters. Use `LedgerCommands` for every new mutation; a UI-only balance change or a second server rule implementation is not acceptable.

Use the pinned Flutter **3.50.1 / Dart 3.14.0** toolchain. Keep `pubspec.lock` and the backend lockfile. Generate Drift code only when its table definitions change, and provide a non-destructive migration plus an upgrade test when changing stored schema.

## Changes

Work on a descriptive feature/fix branch. Open a draft PR while integration gates are still open. Keep pull requests focused. Explain the problem, resulting behaviour and relevant verification. Preserve exact minor-unit arithmetic, linked financial effects, operation identity and recoverable history. Do not silently change the approved financial rules or introduce live services.

Use synthetic fixtures. Never commit financial records, personal exports, credentials, signing keys, SDK installations, local databases or build caches. Keep experimental/incomplete code clearly labelled and separate from enabled app functionality.

## Checks

From app/:

```shell
flutter pub get --enforce-lockfile
flutter analyze --no-pub
flutter test --no-pub --concurrency=1
```

For financial/codec changes, regenerate the server engine from the repository root and run its database contracts:

```shell
node supabase/operations/build-sync-engine.mjs
npm ci --ignore-scripts --prefix supabase/operations
npm test --prefix supabase/operations
npm ci --ignore-scripts --prefix experiments/backend
node experiments/backend/canonical-sync-test.mjs
```

The Edge integration additionally uses Deno **2.9.6**:

```shell
deno check --lock=supabase/functions/finance-sync/deno.lock --frozen-lockfile supabase/functions/finance-sync/index.ts
node experiments/backend/edge-http-test.mjs
```

On Windows set `DENO_BIN` to `deno.exe` if its executable is not on `PATH`. The HTTP contract starts only synthetic localhost services; hosted JWT/provider checks are separate. Format authored server/operation JavaScript and TypeScript with `deno fmt`; never format generated `engine.js`.

Commit generated engine provenance with the source change. CI checks that the compiled server engine matches the reviewed Dart code. Keep provider secrets and signing credentials outside the repository; ordinary PR checks must run without them.

Run the native integration test for changes affecting platform storage or Android integration. Record device, OS and build mode when reporting results. Do not present emulator/desktop success as physical-phone validation.

Update the relevant canonical document rather than creating a competing plan. Keep the original HTML design reference unchanged unless a change is explicitly part of the task.

Report ordinary bugs through GitHub issues with reproducible steps and app/OS versions. Report vulnerabilities privately through [SECURITY.md](SECURITY.md). Contributions follow the [MIT licence](LICENSE); third-party assets need appropriate permissions and notices.
