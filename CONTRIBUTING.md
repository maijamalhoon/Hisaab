# Contributing to Hisaab

Start with the [documentation index](docs/README.md), [approved scope](docs/product/scope.md) and [current checkpoint](docs/delivery/alpha-progress.md). Keep product decisions and technical evidence in the repository.

## Changes

Keep pull requests focused. Explain the problem, resulting behaviour and relevant verification. Preserve exact minor-unit arithmetic, linked financial effects, operation identity and recoverable history. Do not silently change the approved financial rules or introduce live services.

Use synthetic fixtures. Never commit financial records, personal exports, credentials, signing keys, SDK installations, local databases or build caches. Keep experimental/incomplete code clearly labelled and separate from enabled app functionality.

## Checks

From app/:

```shell
flutter pub get
dart run build_runner build
flutter analyze
flutter test --concurrency=1
```

Run the native integration test for changes affecting platform storage or Android integration. Record device, OS and build mode when reporting results. Do not present emulator/desktop success as physical-phone validation.

Update the relevant canonical document rather than creating a competing plan. Keep the original HTML design reference unchanged unless a change is explicitly part of the task.

Report ordinary bugs through GitHub issues with reproducible steps and app/OS versions. Report vulnerabilities privately through [SECURITY.md](SECURITY.md). Contributions follow the [MIT licence](LICENSE); third-party assets need appropriate permissions and notices.
