# Zero-budget Android pilot plan

Status: recommendation and feasibility constraints, updated 2026-12-01. Current requirements: [scope](../product/scope.md). Local debug alpha prereleases have been distributed; no hosted financial service has been deployed. The [implementation review](repository-review-2026-12-01.md) adds verified defects and an initial database-sizing sample.

## Delivery

Begin with the owner's Redmi 6, then a small controlled Android cohort; expand gradually toward a maximum of 500 users only as evidence supports it. Use signed release APKs and a stable application identity/signing key. A GitHub Releases page and a simple static installation page are candidates for public binaries and instructions, with release version, checksum, source, privacy/support and update information.

Keep the signing key private with secure independent recovery copies. Direct-install updates must retain the same signing identity and preserve database keys, records and outbox. Do not ask users to disable device protections broadly. Validate ordinary installation permission prompts and authentic download/upgrade behaviour.

Android outside-store developer-verification requirements are evolving by device/region. Check the applicable official policy before distributing beyond the controlled cohort; do not assume that a free limited-distribution enrollment covers 500 users globally. This remains a distribution validation task, not an immediate Play Store publication requirement. [Official Android developer verification](https://developer.android.com/developer-verification).

Do not promise that a normal iPhone can install an arbitrary IPA from a public link. Immediate iOS distribution is deferred. Preserve platform-neutral domain/sync code and compatible native interfaces, then select a permitted Apple distribution route and validate hardware when iOS release becomes current. Current pilot does not need store accounts, enterprise enrollment or an Apple programme purchase.

## Infrastructure candidate

Supabase Free plus local encrypted data remains the leading low-complexity candidate. It is not yet proven to satisfy all accepted requirements at zero cost.

Current researched limits: 500 MB database, 1 GB file storage and 5 GB egress. MAU allowance is not the constraining metric for 500 people. Count indexes, operation receipts, change feed, review candidates, initial sync, backups and photos. Inactive projects may pause; no managed free automatic backup has been validated. [Pricing](https://supabase.com/pricing), [backup guide](https://supabase.com/docs/guides/platform/backups).

Do not schedule paid Pro/PITR, paid hosting, paid sync or billing activation for this pilot. Historical paid options are comparisons only. No provider resources/accounts have been provisioned by this work.

## Authentication at zero cost

Default Supabase SMTP is team-only and rate-limited, so it is not a public pilot sender. Free transactional SMTP is a candidate requiring actual approval/delivery tests.

Brevo's researched Free plan allows 300 messages/day, with sender/domain and activation restrictions. Five hundred same-day registrations exceed that before retries. Domainless sender rewriting is a documented stopgap, not evidence of dependable production OTP. Use a suitable already-controlled domain/subdomain only if available; none is assumed. Batch onboarding, rate limits and persistent sessions may reduce demand but do not remove the need for recovery/delivery reliability.

Do not replace numeric OTP with magic links, remove email recovery or use a hand-built identity service merely to evade a sender fee. See [backend findings and sources](../../experiments/backend/README.md).

## Hourly recovery constraint

The approved one-hour recovery point remains a readiness gate. Full hourly exports may exhaust free egress: a hypothetical 20 MB per run × 24 × 30 is 14.4 GB/month, excluding ordinary usage; 5 MB/run is 3.6 GB/month. These are examples, not a measured Hisaab dataset.

Evaluate independent encrypted base/incremental recovery with bounded retention, actual checkpoint-age monitoring, file coverage and deletion replay. No off-site free destination, scheduler or complete restore has been validated. GitHub cron may delay/drop and a sleeping personal PC is not an always-on recovery service.

Keep this unresolved openly; no verified zero-cost configuration currently demonstrates every requirement for 500 users. Personal synthetic tests can proceed while this is resolved. Do not advertise an achieved hourly backup promise or broaden real-user financial reliance without evidence. [Security/recovery design](../architecture/security-recovery.md).

## Capacity and staged readiness

| Stage | Evidence needed to proceed |
| --- | --- |
| Isolated feasibility | Preserve completed SQL/crypto evidence; prove native encrypted local save/outbox, exact calculations and release build |
| Owner's Redmi 6 | Actual OS/ABI/security inventory, core financial flows, restart/offline recovery, signed upgrade, performance and accessible UI |
| Small external cohort | Working hosted auth/isolation, private files, cross-device conflict review, tested independent recovery/deletion and honest support/privacy/install instructions |
| Gradual expansion toward 500 | Measured database/egress/OTP growth with safety margin, restore evidence and pilot usability targets; stop new enrollment before quotas threaten existing data |
| Later public Android/iOS release | Platform-specific testing, permitted distribution/memberships if then required and funded, operational capacity reassessment |

Measure per-user data growth and daily active/concurrent workload rather than guessing from registrations. Add quota monitoring and a graceful enrollment stop. Do not drop accepted writes or erase history to remain free.

Increase capacity on the same architecture when funding/need arises. Portable PostgreSQL, explicit command contracts, exports and adapters reduce migration risk; changing stacks merely because user count grows is not the default.

## Immediate engineering continuation

The local alpha build and selected emulator persistence checks now have version-specific evidence in [alpha progress](alpha-progress.md). Continue from the [implementation review's priorities](repository-review-2026-12-01.md#efficient-completion-order): repair enabled financial flows, prove a compatible secure command/sync boundary, and resolve hosted OTP/recovery feasibility and physical-device evidence. Preserve completed experiments; rerun only for relevant changes or newly identified concerns. No additional product approval cycle is needed.

