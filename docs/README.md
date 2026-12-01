# Hisaab documentation

Updated 2026-12-01. **This repository is the single source of truth.** Do not read, update or reconcile ChatGPT Pages. All new decisions and evidence belong here.

## Current position

The product scope is approved. The user has now agreed to proceed to an integrated working alpha, delivered in usable checkpoints. Implementation is underway in app/. The existing Hisaab.html remains a design reference and is unchanged. Technical validation continues alongside development; no hosted/public service has been deployed. See [working-alpha progress](delivery/alpha-progress.md).

The current usability iteration, 0.1.1, has a development APK, 26 passing desktop tests and clean analysis. The earlier 0.1.0 checkpoint also passed an Android 8.1 native persistence scenario. Start personal testing with the [installation and test guide](delivery/alpha-testing.md). The full approved scope is still being implemented; cloud sign-in/sync/backup are not connected in this checkpoint.

An independent [implementation review](delivery/repository-review-2026-12-01.md) reproduced the 26 passing baseline tests and identified nine additional failing client specifications plus backend-scaffold integration/validation gaps. These findings remain unresolved; passing baseline tests do not establish release readiness. The review supplies the next implementation priorities without reopening approved scope.

The initial pilot is personal use followed by gradual Android direct installation for up to **500 users**, with **zero initial spending**. The owner has reported successful save/reopen testing of 0.1.0 on a **Samsung S22**, alongside feedback that the UX needs substantial refinement. The older **Redmi 6** remains an untested performance baseline. Store memberships, store publishing and immediate iOS distribution are deferred. Android and iOS compatibility remains the future public-release target.

Protected records with server-side financial validation, strict data isolation and encrypted storage are approved. A disaster recovery point of at most one hour of synchronized data is also approved as a **target**; no deployed backup system has demonstrated it yet.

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
| [Implementation review](delivery/repository-review-2026-12-01.md) | Independently verified coverage, reproducible defects, risks and prioritized continuation at commit 54ccf4d |
| [Evidence register](research/evidence.md) | Sources, completed research and distinctions between evidence and judgment |
| [Feasibility status](feasibility/README.md) | Actual experiment results and untested requirements |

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

The prototype's SHA-256 before and after consolidation must remain `66E8D232C131036DC66EED7FDF2D9A1F5CBB4C27715D5C38BBD24A29FCA32955`. The earlier audit used a different snapshot, explicitly documented in that review.

