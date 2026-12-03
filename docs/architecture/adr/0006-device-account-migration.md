# ADR 0006: Explicit migration of an unowned device copy

Status: accepted implementation; hosted and physical-device acceptance pending.

## Decision

An existing device-only vault can be claimed by one authenticated Auth UUID only
after an explicit preview and acceptance. Matching email text is never an owner
mapping. Both source and account copies must be unlocked; a source PIN requires
protection of the account copy before acceptance. Source keys and lock policy
are never copied or reset.

The preview validates the encrypted database's ledger and every stored command
hash, replays its ordered operation history in the shared Dart command engine,
and compares exact money, revisions, relationships and history. Device delivery
bookkeeping is excluded from that comparison. Only missing legacy currency,
revision expectations and reversal dates are normalized after stored hash
validation. Original operation IDs remain unchanged. Older profile/currency
preferences may add deterministic nonfinancial compatibility commands. A copy
whose history cannot reproduce its projection is refused and retained.

The service accepts a bounded command batch, never a client financial projection.
Its SQL function verifies the live owner session and SQL revocations; the Edge
handler also checks the independent journal before dispatch. The shared compiled
engine validates every intermediate int64 amount before SQL commits the state,
original operation receipts and a batch receipt in one transaction. The target
must have no prior canonical state, cursor or receipts. Concurrent writes win
that check without a partial import. Only the verified Edge service role can
call this RPC; anonymous, authenticated and archive roles cannot.

## Interrupted acceptance

Before sending money, a local SQLite transaction binds the original copy to its
owner UUID and deterministic batch identity. The same transaction boundary used
by ordinary mutations refuses subsequent writes to a claimed original. Its file,
key and history stay available as a read-only copy for the matching account.
Signed-out use and other accounts cannot open it. The claim is never removed
just because a request timed out or the app went into the background.

A retry sends the same operation IDs and batch. An accepted batch receipt
returns the current canonical projection, including later account changes,
without applying old movements again. The client atomically installs that
projection and accepted operation rows. New local account intent blocks that
replacement. Identity changes, locking and background transitions cancel late
projection. An acknowledged owner deletion hides an associated original and
retains its claim for verified encrypted-file/key cleanup after handles close;
an ordinary outage or foreign deletion response cannot erase it.

## Bounds and consequences

The current bound is 2,048 commands and a 2 MB HTTP body, with a smaller client
margin. Unsupported histories and larger copies remain usable in their original
vault; no partial migration or guessed opening adjustment is substituted. A
review displays record counts, history dates and exact cash/debt/net-worth
totals. Reminders remain off in the account copy until enabled there.

Batch receipts use the existing receipt table, so independent recovery preserves
their deduplication alongside ordinary receipts. General portable-backup owner
checks are unchanged. This flow is separate from forgotten-PIN recovery, which
requires fresh identity verification and a new protected vault.

Local evidence includes real PostgreSQL atomicity, authorization, concurrent
target mutation and deduplication contracts; Flutter interruption, tamper,
precision and protection checks; and small-screen/large-text journey tests.
Hosted migration, valid-owner Edge acceptance, real native upgrade and physical
interruption tests remain distinct release gates.
