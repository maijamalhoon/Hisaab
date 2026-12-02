# PostgreSQL protocol feasibility experiment

Checked 2026-11-30. This directory is an isolated experiment, not Hisaab application code or a complete financial schema.

## Current application contracts (0.2.0 source)

`canonical-sync-test.mjs` applies the actual versioned migrations and shared generated command engine to synthetic native PostgreSQL on loopback port 56443. `edge-http-test.mjs` runs the actual Deno handler with a synthetic localhost Auth/PostgREST adapter and a separate PostgreSQL cluster. Their results are in `docs/feasibility/`; they do not establish hosted providers, two physical devices, off-site recovery or representative 50-user capacity. See [contributor commands](../../CONTRIBUTING.md) and the [operator runbook](../../supabase/operations/README.md). Runtime databases stay ignored.

## Historical protocol result

`results.json` records **11 passing cases** on real native **PostgreSQL 17.12**, Windows x64, Node **v24.19.0**. npm reported zero known dependency vulnerabilities at install. The Docker CLI was available (29.8.1), but its daemon was not running; it was not started or reconfigured. PostgreSQL ran as local processes using packaged zonky binaries through `embedded-postgres`.

The experiment binds exclusively to **127.0.0.1:56439**. Test-only credentials are intentionally in source and only apply to its separate cluster. It creates no OS services, users, containers, paid resources or cloud accounts. The PostgreSQL server was stopped after each run. Synthetic cluster files remain in `runtime/` for inspection.

## Reproduce

From this directory on supported Windows x64 with Node:

```powershell
npm.cmd ci
npm.cmd test
```

The pinned packages are `embedded-postgres@17.12.0-beta.19` and `pg@8.23.1`; the lockfile pins transitives. The package version has a beta suffix, but the executed engine reports PostgreSQL 17.12 (not PostgreSQL beta and not an emulation). The binary wrapper is a third-party dependency, not an official Supabase runtime. `autoRehydrateSymlinks` performs the package's documented binary layout repair if needed.

The script makes a new uniquely named cluster under this directory for each run, loads `schema.sql`, connects real independent clients, runs the checks, writes `results.json`/`postgres.log`, and stops the cluster in `finally`. It does not remove older runs. The fixed port must be free; the script must not terminate a different process to claim it.

## Checks

1. Owner row-level policies isolate two actual PostgreSQL logins. Supplying another owner or a fake JWT setting does not change the actor.
2. Client logins cannot directly mutate tables or assume the privileged command role.
3. A minor-unit value of `9007199254740993`, beyond JavaScript safe integer range, posts and reads exactly as a string; malformed/missing amounts and edit versions fail.
4. Retrying the same operation/payload returns the original receipt and does not repost. Reusing its ID with a changed payload fails.
5. Simultaneous independent income commands both persist, with distinct cursors.
6. Two stale edits yield one accepted revision and one preserved review candidate.
7. Two independently prepared repayments of 600 against 1000 accept one and retain the other for review. Explicit confirmation then posts 400 settlement plus 200 owed-back, with the full 600 cash movement in one transaction.
8. A deliberate exception after mutations rolls back account, obligation, allocation, receipt and cursor.
9. A held transaction blocks a later command on the same vault. A third connection cannot advance its cursor past an uncommitted predecessor.
10. Cross-owner isolation remains true for populated receipt/candidate/allocation/change tables.
11. A negative control demonstrates that plain sequence IDs alone can skip changes: ID 2 commits before ID 1, a reader advances to 2, and a later `id > 2` pull misses ID 1. The per-vault locked cursor avoids this experiment's race.

## Scope and security limitations

- Real multi-connection PostgreSQL semantics were tested. Hosted Supabase, PostgREST, JWT verification/session revocation, email, identity linking, network retry, mobile offline persistence, cloud backups and recovery were **not** tested.
- Owner identity is derived from protected login-to-owner mappings using `session_user`. A real API must replace this with trusted verified request identity; clients must not be allowed to set arbitrary trusted claims.
- The command function is SECURITY DEFINER under a non-login, non-BYPASSRLS executor. Tables are owned by the test admin; RLS is enabled and forced, the executor is subject to owner policies, and only narrow commands are granted. This is a demonstration, not production authorization approval.
- The function models one obligation per repayment. Oldest-first multiple allocation, richer corrections, bills, budgets, refund classification and a complete ledger remain unimplemented.
- Review candidates and receipts are durable; no user conflict-review UI or full resolution lifecycle is implemented.
- SHA256 hashes canonical PostgreSQL jsonb text. A production protocol needs an explicit stable canonicalization/version contract across migrations; a transport JSON string hash is insufficient.
- The deliberate `inject_fault` field and direct database credentials are test instrumentation and must never become application API features.
- This is not a throughput/load test or a production security audit. It proves selected protocol mechanics on a local engine.

## References

- [Embedded Postgres wrapper](https://github.com/leinelissen/embedded-postgres)
- [PostgreSQL Windows distribution information](https://www.postgresql.org/download/windows/)
- [PostgreSQL row security](https://www.postgresql.org/docs/current/ddl-rowsecurity.html)
- [PostgreSQL explicit locking](https://www.postgresql.org/docs/current/explicit-locking.html)

No files in the original `Hisaab` prototype directory were changed.

## Updated zero-budget pilot feasibility (2026-11-30)

Latest direction: personal Android use first, then direct APK distribution to at most 500 users, no paid development or pilot services, Redmi 6 baseline. Store distribution is future work. Native iOS compatibility remains a design constraint. This update supersedes the earlier research assumption that a paid backend would be scheduled for launch; it does not change approved OTP, multi-device conflict, deletion or hourly-backup outcomes.

### Conditional recommendation

Keep Postgres/Supabase as the leading backend candidate while testing its Free plan with a very small controlled cohort. Expand toward 500 only after measuring database growth, sync/file egress, OTP delivery and independent recoverability. A 500-user cap is a product cap, not proof of capacity: 500 MB includes growing transaction/history/receipt data and indexes; 5 GB egress is shared with sync, downloads and exports. The free plan can pause after inactivity, impose quota restrictions, and provides no automatic managed backup. Do not describe it as uninterrupted production-grade hosting.

- [Current Supabase pricing](https://supabase.com/pricing): 500 MB database, 1 GB file storage, 5 GB egress, 50,000 MAU. [Free backup FAQ](https://supabase.com/kb/faqs/platform/free-plan-backups): no automatic backups. [Backup guide](https://supabase.com/docs/guides/platform/backups): maintain external exports on Free, and separately protect file objects.
- [Supabase email SMTP](https://supabase.com/docs/guides/auth/auth-smtp): default sender is team-address-only, currently 2/hour; a public pilot requires custom delivery. It must send numeric OTP, not substitute a magic link.
- [Brevo Free plan](https://help.brevo.com/hc/en-us/articles/208589409-About-Brevo-s-pricing-plans) lists 300 emails/day and no credit-card requirement. [Free limit details](https://help.brevo.com/hc/en-us/articles/208580669-FAQs-What-are-the-limits-of-the-Free-plan) describe transactional queuing beyond the daily limit; delayed OTP can expire before arrival. Five hundred same-day OTP registrations already exceed that quota before retries/recovery. Cohort invitations and persistent sessions can reduce demand but do not remove the limit.
- [Brevo SMTP instructions](https://help.brevo.com/hc/en-us/articles/7924908994450-Send-transactional-emails-using-Brevo-SMTP) require an authenticated domain in their stated setup. [Sender troubleshooting](https://help.brevo.com/hc/en-us/articles/115000188150-Troubleshooting-Issues-with-Brevo-SMTP) permits verification of individual senders but also documents activation/review and domain checks. [Sender compliance guidance](https://help.brevo.com/hc/en-us/articles/14925263522578-Comply-with-Gmail-Yahoo-and-Microsoft-s-requirements-for-email-senders) says free-email From addresses are temporarily replaced with provider addresses as a stopgap. Therefore domainless free-email SMTP is only a candidate for an explicitly approved delivery experiment, not verified dependable pilot authentication. An already controlled suitable domain/subdomain could avoid a new purchase; none has been assumed or provisioned.

### Hourly backup requirement remains unresolved

The protocol spike does not validate off-site backups. Scheduling a full dump every hour is not a sustainable default for Free egress: **20 MB transferred/run × 24 × 30 = 14.4 GB/month**, before sync or avatar traffic. Even 5 MB/run is 3.6 GB/month. These are arithmetic examples, not measurements of Hisaab data.

A candidate design is an encrypted daily base backup plus incremental accepted commands exported hourly, independently retained outside the primary project, with bounded retention, monitoring, deletion replay and a tested full restore. This is substantial work that must preserve schema, categories/budgets, profiles, conflicts, identity-to-vault mappings and necessary files, not only the financial command payloads. No off-site destination, its free capacity or scheduler has been validated; keeping a second copy in the same Supabase project is insufficient disaster isolation.

[GitHub Actions billing](https://docs.github.com/en/billing/concepts/product-billing/github-actions) permits free public standard runners and provides limited private minutes/storage. Private GitHub Free currently has 2,000 minutes/month and 500 MB artifact storage. Approximately 720 hourly jobs/month already consume 720 rounded one-minute jobs before longer work or other CI; snapshots can exhaust the storage allowance. Private financial backups must never be published as public repository artifacts, logs or commits.

[GitHub scheduled-event documentation](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule) explicitly allows delays and dropped jobs, and public schedules disable after 60 days without repository activity. A cron expression alone therefore cannot prove a hard one-hour recovery point. An always-on user's PC also cannot supply this guarantee when asleep/offline. The hourly backup target stays a release gate; do not replace it silently with daily backup or claim it has been met.

### Other candidates do not eliminate these conditions

- [Appwrite native numeric OTP](https://appwrite.io/docs/products/auth/email-otp) and [generic included SMTP](https://appwrite.io/docs/products/auth/message-templates) avoid buying a sending domain for a test. However its [Free inactivity policy](https://appwrite.io/changelog/entry/2026-02-20-1) pauses after seven days without development activity, and [managed backups](https://appwrite.io/docs/products/databases/tablesdb/backups) require Pro/Enterprise. Moving stacks solely for included email shifts, rather than resolves, the recovery/availability work.
- [Firebase Cloud Storage](https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024) requires Blaze/payment-account access; [Firestore backup/restore](https://firebase.google.com/docs/firestore/quotas) also requires billing. [Documented passwordless email sign-in](https://firebase.google.com/docs/auth/flutter/email-link-auth) is email links; numeric OTP adds a separate service. Default same-document offline sync is last-write-wins, which Hisaab cannot use for financial edits.
- [Cloudflare D1 Time Travel](https://developers.cloudflare.com/d1/reference/time-travel/) supplies an included seven-day recovery window and transactional SQL, but custom consumer authentication, email delivery and sync require more work; [R2](https://developers.cloudflare.com/r2/get-started/) requires subscription checkout despite free usage. Avoid expanding bespoke identity infrastructure merely to avoid a hosting fee.

### Evidence still needed before expanding the pilot

1. Deliver real numeric OTP/recovery messages to representative mail providers under a free approved sender, test resend/expiry/queue/abuse limits, and document accepted branding/domain restrictions.
2. Measure the 500-user workload assumptions, receipt/index growth, initial/resume sync, avatars and backup egress against free quotas, with a safety margin and a graceful capacity stop.
3. Restore from an independent encrypted base plus incremental backup into an empty test environment; verify accepted balances/history and replay deletion records before permitting access. Confirm backup-age monitoring; state the actual recovery point achieved.
4. Validate hosted Supabase RLS/session/auth behaviour and API grants separately from this local PostgreSQL experiment. No cloud provisioning has occurred and no claim above substitutes for these checks.

There is no verified zero-cost configuration yet that fulfills every accepted outcome for 500 users. This is a bounded feasibility finding, not a request to purchase services or a decision to drop an outcome.
