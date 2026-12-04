# Backend source and hosted state

The new `20261202062302_canonical_command_sync.sql` migration, `functions/finance-sync/` handler and `operations/` tools are source under review for 0.2.0. **They have not been applied/deployed to the hosted project.** Email/Google and sync build flags remain disabled until the provider/integration stage requested by the owner.

The client and server use the same pure Dart [command interpreter](../app/lib/domain/ledger_commands.dart); generated JavaScript/provenance is committed and verified by CI. Financial values are exact decimal int64 strings, financial commands retain their originating currency, stale edits preserve review intent, and service restores enforce an epoch barrier. See [ADR 0001](../docs/architecture/adr/0001-shared-command-engine.md).

Local PostgreSQL and real Deno HTTP tests use synthetic identity adapters. They cover command validation, concurrent CAS/retry/deduplication, owner/session isolation, immediate deletion revocation and recovery primitives. They do not establish hosted JWT/provider delivery, operational capacity or the agreed one-hour recovery point. Follow the [operator runbook](operations/README.md) and [current delivery gates](../docs/delivery/alpha-progress.md).

## Previously applied foundation (0.1.3)

The repaired schema and authorization foundation are applied to the owner's Hisaab project (`dbabgqndqrfsjusljmmo`). All 13 application tables enforce RLS; the actor requires verified user identity and a matching live, unexpired session. Direct financial table writes and unfinished financial RPCs are denied to client roles. No financial records were uploaded, and app financial sync remains disconnected.

Run `node core-contract-test.mjs` in `experiments/backend` for 13 local contract/role tests. They use synthetic identity tables; live JWT exchange and multi-device sync are separate checks. Hosted advisor checks completed after migrations; new foreign-key indexes are informationally unused on this empty database. The historical standalone identity mapping was removed. Actual migrations are versioned to match the hosted history.

Do not deploy it merely because it is in a migrations directory. Follow the [system design](../docs/architecture/system-design.md), [security model](../docs/architecture/security-recovery.md) and [remaining acceptance gates](../docs/feasibility/README.md).

The owner created the project. No paid plan, branch or service was provisioned. Email/Google provider settings are deferred at the owner's request. The provider rejected numeric-template changes on the default free email provider; custom SMTP is required for the approved OTP flow without upgrading. A callback URL was configured before that deferral, but working authentication is not claimed.
