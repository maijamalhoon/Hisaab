# ADR 0001: One financial command engine for device and server

Status: implemented in the 0.2.0 source; hosted rollout remains gated. Date: 2026-12-02.

## Decision

Use the pure Dart `LedgerCommands` interpreter and `LedgerState` for local writes, offline rebase and authoritative server validation. Compile this same code to JavaScript for the Supabase Edge handler. Do not implement a second set of financial rules in TypeScript or SQL.

```mermaid
flowchart LR
  UI[Flutter forms] --> C[FinanceController commands]
  C --> DB[Atomic SQLite commit]
  DB --> D[Shared Dart domain engine]
  D --> DB
  DB --> O[Durable outbox]
  O --> E[Authenticated Edge handler]
  E --> J[Compiled shared engine]
  J --> P[PostgreSQL compare-and-swap and receipt]
  P --> S[Canonical snapshot]
  S --> R[Decode and replay unsent commands]
  R --> DB
```

The device commits a projection and outbox intent together. The server verifies the user and live session, applies the shared interpreter, and commits its snapshot and operation receipt together. An acknowledgment is accepted only for an explicit accepted/review result. Retry with the same operation identity and payload; changing the operation identity to hide a retry can duplicate money.

## Invariants

- Money uses Dart `BigInt` constrained to signed int64. Wire amounts and cursors are integer decimal strings. Never route money through JavaScript `Number` or floating-point calculations.
- The caller never supplies trusted account ownership. The Edge handler verifies identity; private database functions recheck the live session and deletion register.
- Every financial command freezes its originating currency; mismatches become review candidates without converting or relabeling amounts. First upload of the public, never-synced 0.1.3 outbox persists its vault currency before transport.
- Financial form drafts capture currency on opening, use it for amount prefixes/reviews and pass it to the command. A first sync can replace local currency; saving an older draft must then fail visibly without relabelling its amount. Confirmation dialogs retain the reviewed reference IDs and display snapshot even when live selection lists refresh underneath them.
- Metadata/balance edits carry an expected revision. Stale edits retain their intent for review. Independent movements reapply against the latest canonical state and still enforce balances and references.
- Open editors capture the revision with the displayed record, not when Save runs. Account/person/category/profile edits and budget-rule versions preserve this expectation through the controller; balance/value confirmation captures the exact reviewed account revision. Loading current details explicitly replaces the draft after confirmation and reads the newest snapshot after that confirmation. Do not silently refresh the draft or replace its expectation with the current revision at save time.
- Category corrections and transaction archive changes append audit entries. A financial correction reverses the old linked effects and records its replacement in one local/server command.
- Pulls and pending replay replace the local projection atomically. Device preferences, database keys, PIN policy and session credentials are outside the financial wire model.
- A restored service epoch requires explicit device reconciliation. Resend original operation identities so recovered receipts deduplicate already restored work.
- Schema upgrades and portable restores preserve original operation identities. Do not erase an occupied vault to force a restore.

## Module boundaries

| Module | Responsibility |
| --- | --- |
| `app/lib/domain/` | Pure commands, immutable projections, exact amounts, wire codec and grounded comparisons; no Flutter, database, network or native APIs |
| `app/lib/application/finance_controller.dart` | Builds commands and coordinates persistence, reminders and sync; does not duplicate domain rules |
| `app/lib/data/` | Encrypted SQLite, atomic outbox/projection writes, migrations and authenticated portable backups |
| `app/lib/sync/canonical_sync.dart` | Transport, retry, acknowledgments, conflicts, canonical rebase and restore-epoch review |
| `app/lib/auth/` | Managed account sessions, OTP/Google entry and per-user vault routing |
| `app/lib/security/device_lock.dart` | Optional PIN/access policy and supported biometrics; OS-protected database keys remain independent |
| `app/lib/security/secure_key_store.dart` | Narrow platform-storage seam shared with deterministic tests |
| `app/lib/ui/` | Accessible forms, review, navigation and feedback; no direct money arithmetic beyond displaying domain results |
| `supabase/functions/finance-sync/` | Authenticated server adapter plus generated shared engine |
| `supabase/migrations/` | Denied direct mutation, live-session boundary, canonical snapshots/receipts and deletion lifecycle |
| `supabase/operations/` | Reproducible engine build and operator backup/restore tooling |

The historical `vault_service.dart` envelope experiment and `sync_service.dart` group scaffold are not the active application path. Keep their historical evidence distinct from the new production path; never enable them as a shortcut.

[ADR 0002](0002-independent-revocations.md) defines the independent journal gate, restricted legacy grants and deletion/recovery boundary around this interpreter.

## Storage and versioning

Protocol version 1 serializes the complete financial state. PostgreSQL serializes concurrent writes per owner using a cursor and compare-and-swap; it does not accept client projections. Unchanged-cursor polls omit the snapshot, and background polling pauses. The earlier relational scaffold remains protected and is not a parallel source of financial truth.

Whole snapshots and bounded inline PNG avatars keep the first pilot inspectable but have explicit payload/storage ceilings. Photos selected on the device are resized to 120 pixels and re-encoded as PNG before sync, removing original file metadata. Pilot capacity and egress must be measured with representative records and photos. Future incremental transport or separate object storage must be a reviewed protocol migration, not an invisible change to posting rules.

The outbox contains this device's durable commands, not a fabricated copy of another device's command history. A portable restore accepts canonical entries marked accepted even when they originated elsewhere; local/pending entries must retain their original outbox command. Server projections remain the only source of online acceptance.

People avatar seeds select stable bundled portraits and private photos take precedence. Profiles accept an optional seed with a default of zero; the current backup/sync representation preserves it without a schema bump.

Archived categories cannot be selected for new expenses, refunds, shared expenses, bills, budgets or corrections. Existing bills may retain their original archived category when paid, preserving the original financial commitment and spending history. A newly chosen payment override must be active. Missing references after canonical rejection/reversal are recoverable UI states: retain open drafts, disable invalid actions and provide a review route.

Noncash write-offs use `forgive_obligation` through the same interpreter, outbox, sync and backup path. They require originating currency, an expected obligation revision, a bounded reason and a date on or after debt creation. They reduce only the selected obligation and change net worth according to its direction; they never move account cash or enter category spending. Reversal restores the linked obligation. A bill closed partly or fully by waiver is not labelled Paid. `edit_bill_category` changes only future payments' default, checks the displayed obligation revision and leaves earlier payment categories intact.

Local schema 2 adds device preferences; schema-1 upgrade retention has a regression test. Encrypted portable snapshots accept the old schema-1 format and the current format. New encrypted backups include profile/photos; readable exports omit image data. Authentication and app-PIN secrets are never portable financial records.

## Generated engine

Run `node supabase/operations/build-sync-engine.mjs` after a domain/interpreter/codec change. On Windows, set `DART_BIN` to the Flutter SDK's actual `dart.exe`. Commit `engine.js` and `engine-manifest.json`; compiler diagnostics and maps stay ignored. CI rebuilds with pinned Flutter/Dart, checks provenance, and runs the PostgreSQL contracts. Do not hand-edit generated JavaScript.

## Rollout and limits of evidence

A green unit/widget/SQL run does not prove hosted JWT propagation, real OTP delivery, physical biometrics, notification delivery, a one-hour recovery point or 30-day off-site deletion. Track those gates in the current delivery checkpoint. Enable the email, Google and sync build flags only after the matching hosted integration checks. Never label a local commit or a draft PR as a deployed production service.
