# Hisaab documentation

Updated 2026-12-01. **This repository is the single source of truth.** Do not read, update or reconcile ChatGPT Pages. All new decisions and evidence belong here.

## Current position

The product scope is approved. Implementation continues in app/ through usable checkpoints. The existing Hisaab.html remains unchanged as a design reference. The authorized Supabase project now has the protected database foundation applied; financial synchronization remains gated and no public production service has been released. See [working-alpha progress](delivery/alpha-progress.md).

The current testing prerelease is [0.1.3](https://github.com/maijamalhoon/Hisaab/releases/tag/v0.1.3-alpha). The **0.1.3 source** includes expanded local finance flows, authentication screens, monthly spending visuals, optional payment reminders, portable encrypted backup/restore and readable exports. The latest desktop suite passes 77 tests with clean analysis. Earlier APK/native results remain version-specific. Start testing with the [installation and test guide](delivery/alpha-testing.md). Provider settings are deferred; full sync, native app lock, recovery/deletion and complete UI/UX remain unfinished.

The initial pilot is personal use followed by gradual Android direct installation for up to **50 users**, with **zero initial spending**. The owner currently has a **Redmi 13** and requests the APK before USB testing. The earlier report of 0.1.0 save/reopen on Samsung S22 and its UX feedback remains historical. The older **Redmi 6** remains an untested compatibility/performance target pending access. Store memberships, store publishing and immediate iOS distribution are deferred. Android and iOS compatibility remains the future public-release target.

Protected records with server-side financial validation, strict data isolation and encrypted storage are approved. A disaster recovery point of at most one hour of synchronized data is also approved as a **target**; no deployed backup system has demonstrated it yet.

The 0.2.0 completion work is being reviewed on a feature branch. Its shared command engine, recovery/SQL contracts and native build evidence are recorded in the delivery checkpoint; it is not a new published APK or a completed hosted rollout. See [the developer architecture decision](architecture/adr/0001-shared-command-engine.md).

## Canonical documents

| Document | Purpose and authority |
| --- | --- |
| [Product scope](product/scope.md) | Approved behaviour, boundaries and current release sequence |
| [Acceptance criteria](product/acceptance.md) | Required outcomes; passing evidence is tracked separately |
| [Prototype review](product/prototype-review.md) | Completed screen/component/source audit and research recommendations |
| [Decision register](decisions.md) | Approval status and explicit supersession |
| [System design](architecture/system-design.md) | Proposed financial model, offline writes and synchronization protocol |
| [Technology evaluation](architecture/technology-evaluation.md) | Comparisons, provisional stack and outstanding experiments |
| [Security and recovery](architecture/security-recovery.md) | Security boundaries, key lifecycle, deletion and backup design |
| [Pilot delivery plan](delivery/pilot-plan.md) | Zero-budget operation, distribution, capacity and readiness gates |
| [Working-alpha progress](delivery/alpha-progress.md) | Current implementation checkpoint, usable-build status and remaining whole-product work |
| [Evidence register](research/evidence.md) | Sources, completed research and distinctions between evidence and judgment |
| [Feasibility status](feasibility/README.md) | Actual experiment results and untested requirements |
| [Repository review](delivery/repository-review-2026-12-01.md) | Consolidated implementation assessment, reproduced defects, Windows continuation and prioritized completion |

## Working conventions

1. Change the relevant canonical document when a decision changes; add a concise entry to the decision register.
2. Distinguish **approved requirement**, **recommended design**, **observed result** and **unverified dependency**. Approval of scope does not mean tests have passed.
3. Keep one normative home for each subject. Other documents link to it rather than maintaining competing plans.
4. Preserve evidence and runnable focused experiments. Do not rerun completed checks solely because documentation moved.
5. Never commit real records, tokens, signing keys, provider credentials, private backups or runtime database clusters.
6. Do not silently relax financial, privacy or recovery requirements to fit a free tier. Identify and validate the constraint before broadening access.

The [historical recovered record](history/2026-11-30-recovered-planning-record.md) preserves earlier snapshots and proposals for provenance only. It is frozen, contains superseded text and is **not** another active plan.

## Consolidation boundary

At the original documentation consolidation, the project had no Git metadata and no publication had occurred. The user subsequently authorized GitHub organization/publication. The repository now preserves both the prior remote history and local work, with source, canonical Markdown documentation and a [0.1.0 Android prerelease](https://github.com/maijamalhoon/Hisaab/releases/tag/v0.1.0-alpha) published at [maijamalhoon/Hisaab](https://github.com/maijamalhoon/Hisaab). No hosted financial service or paid infrastructure has been provisioned.

The prototype's canonical Git-blob/LF SHA-256 remains `66E8D232C131036DC66EED7FDF2D9A1F5CBB4C27715D5C38BBD24A29FCA32955`. Git's Windows CRLF checkout produces a different raw-file hash without a source change; current evidence records both the working-copy hash and normalized preservation check. The earlier audit used a different snapshot, explicitly documented in that review.

