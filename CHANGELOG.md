# Changelog

## 0.1.1-alpha — 2026-12-01

First usability iteration after the owner's Samsung S22 feedback. This is still a local working alpha, not the finished product.

- Open the money-action chooser directly from +; remove the intermediate Record money menu and transaction-type dropdown.
- Group everyday actions and personal loans/payments, with consistent plain-language form titles. Keep account/person setup accessible in the same sheet.
- Continue into the selected action after first-account setup.
- Add gentle action press feedback, short destination fades, save progress and optional touch feedback. Respect the device's reduced-motion setting; persist the touch-feedback preference.
- Record the owner's report that 0.1.0 saves and reopens on a Samsung S22. This is a reported smoke result, not full device validation.

The full product scope remains unchanged. Bills/budget interfaces, recovery, authentication, synchronization and broader workflow/design refinement remain in progress.

## 0.1.0-alpha — 2026-12-01

First local working Android checkpoint.

- Added the Flutter Home, People and Money experience, account/person creation, lending/borrowing, partial/full repayment, editable allocations and reviewed excess splits.
- Connected exact financial calculations, encrypted local persistence, linked history, transfers, income/expenses, reversals and privacy masking.
- Added a separate fictional demo, bundled typography, light/dark appearance and accessibility/layout checks.
- Preserved approved product scope, research, architecture and technical experiment evidence in the repository.
- Verified 23 desktop tests, clean analysis and the Android 8.1 native persistence scenario.

Cloud authentication, synchronization, backup, full remaining feature UI and public-release readiness are not included yet. See [progress](docs/delivery/alpha-progress.md).
