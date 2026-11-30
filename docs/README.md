# Hisaab documentation

Updated 2026-11-30. **This repository is the single source of truth.** Do not read, update or reconcile ChatGPT Pages. All new decisions and evidence belong here.

## Current position

The product scope has been approved. The coordinated architecture, feasibility and technology selection phase is underway. Focused isolated experiments are authorized; production implementation and prototype redesign have not started.

The initial pilot is personal use followed by gradual Android direct installation for up to **500 users**, with **zero initial spending**. The first physical test baseline is the owner's **Redmi 6**. The device's actual OS, ABI, memory and native security capabilities have not yet been measured. Store memberships, store publishing and immediate iOS distribution are deferred. Android and iOS compatibility remains the future public-release target.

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

The local project folder had no Git metadata at consolidation time. Files have been saved inside the requested project folder; no remote push, Git initialization, commit, deployment or paid service provisioning has been performed. The source repository referenced during research is [maijamalhoon/Hisaab](https://github.com/maijamalhoon/Hisaab).

The prototype's SHA-256 before and after consolidation must remain `66E8D232C131036DC66EED7FDF2D9A1F5CBB4C27715D5C38BBD24A29FCA32955`. The earlier audit used a different snapshot, explicitly documented in that review.

