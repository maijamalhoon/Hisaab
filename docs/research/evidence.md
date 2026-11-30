# Research and evidence register

Consolidated 2026-11-30 from completed work; no new research round or repeat audit was required for migration. Sources can change, particularly pricing, quotas and distribution policy. Recheck when a concrete integration/release depends on them.

## Evidence classes

Observed means a file/tool result/experiment actually inspected or run here. Documented means a primary source describes behaviour, not a Hisaab integration test. Recommended means product/engineering judgment. Unverified means required evidence is still absent.

Approved product decisions are choices, not empirical findings. No competitor pattern proves demand, retention or improved financial outcomes for Hisaab.

## Completed rounds

1. Prototype and mobile patterns: full source-defined screen/component/action/calculation/persistence audit of the earlier HTML snapshot; official design/accessibility and leading finance-app documentation.
2. Debt/payment and scope boundaries: existing vs new debt, both directions, allocation/excess, savings/goals, bills, cash-based budgets/refunds, ownership/recovery.
3. Architecture/feasibility: mobile/local stores, exact arithmetic, command transactions, multi-device conflicts/cursors, identity/native keys, free SMTP/storage/backup/distribution.
4. Focused experiments: real PostgreSQL concurrency/authorization/atomicity and software cryptographic envelopes. Evidence preserved without rerun.

## Product evidence

The [prototype review](../product/prototype-review.md) contains the full inventory, financial examples, source-colour contrasts, citations and implications. Sources include Splitwise, Tricount, Spendee, Wallet, YNAB, Copilot, Apple onboarding/charts/notifications, W3C contrast/focus/accessible authentication, Android accessibility and CFPB well-being.

Browser policy blocked the original interactive walkthrough. Source audit and six supplied screenshots do not prove mobile keyboard/motion/accessibility behaviour. No user study has run. Pilot comprehension/task criteria are targets, not findings.

Earlier audited source hash: `65AF28423DFF54A4D96FDC872E8DDA8182437A8BA4B56ECC4080D4B17B9D1E3D`. Current prototype hash before consolidation: `66E8D232C131036DC66EED7FDF2D9A1F5CBB4C27715D5C38BBD24A29FCA32955`. The earlier audit does not establish coverage of later user edits.

## Technical findings

| Finding | Evidence / consequence |
| --- | --- |
| Exact arithmetic needs explicit discipline | SQLite INTEGER vs floating-point guidance; PostgreSQL spike passed a value above JavaScript safe-integer range |
| Sequence-only cursors can skip commits | Actual negative control reproduced it; per-vault serialization passed focused checks |
| Financial edits cannot use silent LWW | Firestore documents default same-document LWW; Hisaab retains semantic conflicts |
| Encryption integration changed | Current Drift docs use SQLite3MultipleCiphers; native verification remains required |
| Prompt success alone is not protected key access | Android/Apple/OWASP sources; software model does not prove native enforcement |
| Free MAU does not ensure usable OTP | Supabase default SMTP is team-only; free external delivery conditions unresolved |
| Daily backups do not meet hourly recovery | Actual checkpoint age, independent storage and files/configuration must be tested |
| 500 registrations do not prove capacity | Peak use, growth, egress and recovery workload are unmeasured |
| iOS-compatible design is not tested iOS delivery | No build or physical iPhone test has run |

## Preserved technical sources

- [docs.flutter.dev/app-architecture/design-patterns/offline-first](https://docs.flutter.dev/app-architecture/design-patterns/offline-first)
- [drift.simonbinder.eu/platforms/encryption/](https://drift.simonbinder.eu/platforms/encryption/)
- [docs.expo.dev/versions/latest/sdk/sqlite/](https://docs.expo.dev/versions/latest/sdk/sqlite/)
- [www.sqlite.org/floatingpoint.html](https://www.sqlite.org/floatingpoint.html)
- [supabase.com/pricing](https://supabase.com/pricing)
- [supabase.com/docs/guides/auth/auth-email-passwordless.md](https://supabase.com/docs/guides/auth/auth-email-passwordless.md)
- [supabase.com/docs/guides/auth/auth-smtp](https://supabase.com/docs/guides/auth/auth-smtp)
- [supabase.com/docs/guides/platform/backups.md](https://supabase.com/docs/guides/platform/backups.md)
- [supabase.com/docs/guides/auth/sessions.md](https://supabase.com/docs/guides/auth/sessions.md)
- [firebase.google.com/docs/firestore/manage-data/enable-offline](https://firebase.google.com/docs/firestore/manage-data/enable-offline)
- [firebase.google.com/docs/firestore/manage-data/transactions](https://firebase.google.com/docs/firestore/manage-data/transactions)
- [appwrite.io/docs/products/databases/tablesdb/transactions](https://appwrite.io/docs/products/databases/tablesdb/transactions)
- [developer.apple.com/programs/enroll/](https://developer.apple.com/programs/enroll/)
- [support.google.com/googleplay/android-developer/answer/6112435?hl=en](https://support.google.com/googleplay/android-developer/answer/6112435?hl=en)
- [docs.github.com/en/billing/concepts/product-billing/github-actions](https://docs.github.com/en/billing/concepts/product-billing/github-actions)
- [SQLite foreign keys](https://www.sqlite.org/foreignkeys.html)
- [PostgreSQL transaction isolation](https://www.postgresql.org/docs/current/transaction-iso.html)
- [PostgreSQL pg_dump](https://www.postgresql.org/docs/17/app-pgdump.html)
- [GitHub scheduled-job limitations](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule)
- [Android Keystore](https://developer.android.com/privacy-and-security/keystore)
- [OWASP biometric key-use weakness](https://mas.owasp.org/MASWE/MASVS-AUTH/MASWE-0020/)
- [Flutter iOS setup](https://docs.flutter.dev/platform-integration/ios/setup)
- [Android developer verification](https://developer.android.com/developer-verification)

Detailed current free SMTP/backup/provider citations: [backend report](../../experiments/backend/README.md). Native key/OS backup/cipher citations: [security report](../../experiments/security/README.md).

## Historical cost comparisons

Earlier research considered Play registration, Apple membership, Supabase Pro/daily backups and paid PITR. These are future comparisons, not current purchases or requirements. Original facts/wording are in the [frozen recovered record](../history/2026-11-30-recovered-planning-record.md).

Latest zero-budget direct installation supersedes the paid-at-launch assumption. Preserving comparisons does not activate billing or promise current prices.

## Provenance

The frozen recovered record retains last available snapshots, individual decisions, whole-scope approval and original architecture draft. It contains outdated proposals for auditability only. [Scope](../product/scope.md) and [decisions](../decisions.md) govern current work. No further Pages access or reconciliation is required.

