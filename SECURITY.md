# Security policy

Hisaab is an early local alpha, not a production financial service. Use synthetic/test data. Connected identity, synchronization, backup, biometric key gating and disaster recovery are not yet validated or enabled.

## Report privately

Use [GitHub private vulnerability reporting](https://github.com/maijamalhoon/Hisaab/security/advisories/new). Do not post financial records, tokens, encryption keys, private backups or exploit details in a public issue.

Include the affected version/commit, platform, synthetic reproduction and expected/observed behaviour. No response-time guarantee or bug bounty is currently offered.

## Current boundaries

The enabled alpha uses encrypted local SQLite and platform-protected key storage. This is not end-to-end encryption or a guarantee against a compromised device.

The backend migration and the custom app-lock/sync scaffolds are experimental, unapplied or disconnected. They must not be treated as production-approved components. See [security/recovery design](docs/architecture/security-recovery.md) and [remaining validation](docs/feasibility/README.md).

Debug APKs are for personal testing. Production signing and public release readiness are separate gates.
