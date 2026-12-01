# Proposed system architecture

Status: evidence-backed architecture recommendation with Supabase selected as database/backend and Vercel selected for the public landing/download page only (user clarification 2026-12-01). Focused parts are tested; the full system is not implemented or validated. Product authority: [scope](../product/scope.md). Current constraints: Windows development, Android-first/Redmi 6, zero initial spend, gradual initial pilot up to 50 users, future iOS compatibility. A complete browser finance app is outside this release.

## Boundaries

Use one mobile application codebase, an encrypted local relational store, one authoritative relational backend, managed identity and private file storage. Keep feature modules and transport/storage interfaces explicit. Avoid microservices, a separate message broker, a full-stack marketing server and paid synchronization middleware until measured need justifies them.

```mermaid
flowchart TD
    UI["Mobile feature UI"] --> Domain["Validated financial commands"]
    Domain --> Local["Encrypted SQLite: projection + outbox"]
    Local --> Sync["Command/pull sync coordinator"]
    Sync --> API["Authenticated command API"]
    API --> DB["PostgreSQL: validate + atomic journal + receipt + change group"]
    Auth["Managed identity"] --> API
    DB --> Feed["Per-vault ordered changes"]
    Feed --> Sync
    Files["Private avatar storage"] --> API
    DB -. "Required, not yet validated" .-> Backup["Independent encrypted recovery copies"]
```

The local store is the immediate durable interaction boundary. The server decides accepted shared state across the user's devices. UI state management is not financial persistence.

## Financial model

One vault per identity: owner, fixed currency/precision, active/deleting status, protocol epoch and monotonically committed revision. Records include people; bank/cash/savings/investment accounts; obligations with origin, direction and due dates; payments and explicit allocations; dated valuations; categories; calendar-month budgets/defaults/overrides; journal entries/components; operation receipts; review candidates; device cursors and change groups.

Use exact integer minor units, checked BigInt arithmetic and explicit signed 64-bit storage limits. Transport monetary values as decimal integer strings. Strictly parse complete supported input; reject extra decimals, overflow and nonfinite/malformed values. All financial totals, budgets and exports derive from the same accepted facts. UI compact formatting never enters calculations.

Use an internally balanced journal or equivalent enforceable posting model for assets, liabilities, income, expense, openings and valuation adjustments. This is an engineering invariant, not accounting terminology imposed on users. Projected balances are rebuildable; do not maintain unrelated editable account and person totals.

Budget spending uses semantic personal cash-expense/refund components. Bill creation changes liability/net worth but does not count as budget spending; paid portions do. Loan principal, internal transfers and contributions are not ordinary spending. Corrections/reversals preserve accepted history and compensate every linked effect. Category-history rules live in product scope.

Enforce ownership through composite foreign keys and uniqueness constraints, not just query filters. Accepted payment allocations cannot exceed eligible remaining obligations unless an explicitly confirmed excess split creates the corresponding opposite obligation.

## Local write

1. Validate command intent: random operation ID, device/protocol, effective date, amounts as strings, target IDs, relevant expected revisions, chosen allocations and explicit split consent.
2. In one local database transaction, save the command, outbox state and provisional projections.
3. Show Saved on device only after commit. Distinguish pending/review state from server-confirmed totals.
4. On error retain the draft; on restart recover the committed outbox. Independent taps/retries must retain the same operation identity.

Pending projections must not masquerade as accepted journal entries. Reapply remaining pending operations over canonical state after each accepted change; retain invalidated intent as review-needed rather than hiding it.

## Server command transaction

Derive owner from verified identity; never trust an owner field in the payload. Check account/vault status, session/device access and protocol support on every path. Acquire a short per-vault row lock, then in one transaction:

- Check operation ID and canonical payload hash. Same ID/payload returns its stored result; changed payload under the same ID is rejected.
- Validate ownership, references, currency, exact bounds, expected revisions and financial invariants.
- Append postings, allocations and required object revisions.
- Commit receipt and one complete change group with the vault's next cursor.
- For a semantic stale conflict, retain the candidate/provenance and current accepted version for review, without half-posting the intended movement.

The per-vault lock is a deliberately simple pilot serialization boundary. Separate users can transact independently. Measure lock time and command throughput before considering a more complex partitioning design.

Financial tables must not expose generic client mutation routes that bypass this transaction. Use narrow database privileges and RLS; any privileged command function needs a fixed search path, minimal grants, explicit identity validation and review.

## Conflict policy

| Case | Behaviour |
| --- | --- |
| Independent new entries | Preserve both; do not pick a device clock winner |
| Identical operation retry/lost acknowledgment | Return prior result; never post again |
| Same operation ID with different payload | Reject mismatch and preserve diagnosis without leaking financial payloads |
| Stale edit to financial object | Retain candidate and accepted state; explicit review |
| Concurrent allocation consumes remaining debt | Retain intended amount and allocations for review |
| Conflicting budget-limit edits | Preserve versions and resolve explicitly; do not silently rewrite a past budget |
| Archive/deletion vs pending write | Check active state and retain recoverable local intent; account deletion blocks acceptance |
| Long-offline client beyond feed retention | Bootstrap a consistent snapshot and watermark while retaining its outbox |

Example: two devices each record receipt 600 against a 1,000 receivable. First acceptance leaves 400. The second 600 remains review-needed with its actual intended cash receipt. User may confirm 400 settlement plus 200 owed back, allocate elsewhere or correct a duplicate. Do not discard the entry, post only 400 silently or create a 200 payable without consent. After confirmed resolution, full cash movement posts exactly once.

## Pull synchronization

Use a durable per-vault cursor reflecting commit order. Raw SQL sequence IDs and client timestamps are unsuitable: a later ID can commit before an earlier one. The [backend experiment](../../experiments/backend/README.md) demonstrates this failure and a serialized cursor.

Pull complete groups after the stored cursor. Apply incoming canonical state, outbox acknowledgments and cursor atomically. Pagination must not split a group and lose the remainder. Realtime events only wake synchronization; durable pull must repair missed events.

A consistent snapshot carries a watermark. Resume from it without gaps, retain pending operations, and use a server restore epoch to force resynchronization after disaster restoration. Preserve receipts long enough for supported offline retry and define protocol/version retention before implementation.

Sync on foreground/resume/connectivity and after local changes. Background execution and push are best effort. Do not promise instant remote edits, reminder cancellation or background synchronization on a disconnected/locked device.

## Failure handling and lifecycle

Specify state transitions for draft, locally committed, uploading, accepted, rejected/review-needed and reversed; avoid one ambiguous success dot. Cancellation/retry/back navigation must not lose valid data.

Each installation/account owns a separate encrypted database and key. On sign-out, seal unsynced records under the original account rather than uploading them as a new user. See [security and recovery](security-recovery.md).

Schema migration and app updates preserve pending operation IDs and old formats or provide an explicit conversion. Test interrupted migrations and signed APK upgrades. Accepted server changes remain authoritative; no destructive whole-snapshot replacement.

## Validation status

Real PostgreSQL tests support isolated atomicity, RLS, exact integers, idempotency, concurrency and cursor mechanics. They do not prove hosted identity, full ledger rules, mobile outbox durability, network sync, load capacity or backups. See [feasibility status](../feasibility/README.md) before treating any component as validated.

