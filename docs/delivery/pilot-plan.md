# Zero-budget Android pilot plan

Status: delivery plan and feasibility constraints, updated 2026-12-01. Current requirements: [scope](../product/scope.md). Android development prereleases have been distributed; this repository does not demonstrate a deployed connected financial service.

## Delivery

Begin with the owner's current **Redmi 13**, retain Redmi 6 as an older-device target pending access, then use a small controlled Android cohort; expand gradually toward an initial pilot of at most 50 users only as evidence supports it. Use signed release APKs and a stable application identity/signing key. Vercel is selected for the landing page and APK download experience only, with release version, checksum, source, privacy/support and update information. Existing GitHub Releases can remain the versioned binary source linked by that page; no complete browser finance app is planned.

Keep the signing key private with secure independent recovery copies. Direct-install updates must retain the same signing identity and preserve database keys, records and outbox. Do not ask users to disable device protections broadly. Validate ordinary installation permission prompts and authentic download/upgrade behaviour.

Android outside-store developer-verification requirements are evolving by device/region. Check the applicable official policy before distributing beyond the controlled cohort; do not assume that a free limited-distribution enrollment covers the intended users globally. This remains a distribution validation task, not an immediate Play Store publication requirement. [Official Android developer verification](https://developer.android.com/developer-verification).

Do not promise that a normal iPhone can install an arbitrary IPA from a public link. Immediate iOS distribution is deferred. Preserve platform-neutral domain/sync code and compatible native interfaces, then select a permitted Apple distribution route and validate hardware when iOS release becomes current. Current pilot does not need store accounts, enterprise enrollment or an Apple programme purchase.

## Infrastructure and growth

The current initial pilot is capped at 50 users with zero spending. The owner intends to fund infrastructure as usage grows; this is not a permanent 50-user product limit. Supabase is the selected database/backend provider, alongside encrypted local data. Its Free plan is not yet proven to satisfy all accepted requirements at zero cost. Vercel landing/download hosting does not provide database disaster recovery or replace the financial command/sync boundary.

Current researched limits: 500 MB database, 1 GB file storage and 5 GB egress. MAU allowance is not the constraining metric for 50 pilot users. Count indexes, operation receipts, change feed, review candidates, initial sync, backups and photos. Inactive projects may pause; no managed free automatic backup has been validated. [Pricing](https://supabase.com/pricing), [backup guide](https://supabase.com/docs/guides/platform/backups).

Do not schedule paid Pro/PITR, paid hosting, paid sync or billing activation for this pilot. Historical paid options are comparisons only. No provider resources/accounts have been provisioned by this work.

## Authentication at zero cost

Default Supabase SMTP is team-only and rate-limited, so it is not a public pilot sender. Free transactional SMTP is a candidate requiring actual approval/delivery tests.

Brevo's researched Free plan allows 300 messages/day, with sender/domain and activation restrictions. The initial 50-user cohort reduces expected demand, but sender activation, sign-in/recovery retries and actual delivery still need validation. Domainless sender rewriting is a documented stopgap, not evidence of dependable production OTP. Use a suitable already-controlled domain/subdomain only if available; none is assumed. Batch onboarding, rate limits and persistent sessions may reduce demand but do not remove the need for recovery/delivery reliability.

Do not replace numeric OTP with magic links, remove email recovery or use a hand-built identity service merely to evade a sender fee. See [backend findings and sources](../../experiments/backend/README.md).

## Hourly recovery constraint

The approved one-hour recovery point remains a readiness gate. Full hourly exports may exhaust free egress: a hypothetical 20 MB per run × 24 × 30 is 14.4 GB/month, excluding ordinary usage; 5 MB/run is 3.6 GB/month. These are examples, not a measured Hisaab dataset.

Evaluate independent encrypted base/incremental recovery with bounded retention, actual checkpoint-age monitoring, file coverage and deletion replay. No off-site free destination, scheduler or complete restore has been validated. GitHub cron may delay/drop and a sleeping personal PC is not an always-on recovery service.

Keep this unresolved openly; no verified zero-cost configuration currently demonstrates every requirement for 50 pilot users. Personal synthetic tests can proceed while this is resolved. Do not advertise an achieved hourly backup promise or broaden real-user financial reliance without evidence. [Security/recovery design](../architecture/security-recovery.md).

## Capacity and staged readiness

| Stage | Evidence needed to proceed |
| --- | --- |
| Isolated feasibility | Preserve completed SQL/crypto evidence; prove native encrypted local save/outbox, exact calculations and release build |
| Owner's current Redmi 13 | Actual model/OS/ABI/security inventory, core financial flows, restart/offline recovery, upgrade behaviour and accessible UI |
| Redmi 6 older-device target | Availability, actual OS/ABI/security inventory and measured release performance; current Redmi 13 testing cannot substitute for it |
| Small external cohort | Working hosted auth/isolation, private files, cross-device conflict review, tested independent recovery/deletion and honest support/privacy/install instructions |
| Gradual expansion toward 50 | Measured database/egress/OTP growth with safety margin, restore evidence and pilot usability targets; stop new enrollment before quotas threaten existing data |
| Later public Android/iOS release | Platform-specific testing, permitted distribution/memberships if then required and funded, operational capacity reassessment |

Measure per-user data growth and daily active/concurrent workload rather than guessing from registrations. Add quota monitoring and a graceful enrollment stop. Do not drop accepted writes or erase history to remain free.

Increase capacity on the same architecture when funding/need arises. Portable PostgreSQL, explicit command contracts, exports and adapters reduce migration risk; changing stacks merely because user count grows is not the default.

## Immediate engineering continuation

Continue the unfinished native local-store/build experiment from existing toolchain setup. Do not rerun successful SQL or cryptography checks solely due to migration. Next resolve hosted OTP/recovery feasibility and the native device evidence. No additional product approval cycle is needed for these already-authorized experiments.

