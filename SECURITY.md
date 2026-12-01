# Security policy

Hisaab is an early testing alpha, not a production financial service. Use synthetic/test data. Identity-provider delivery, financial synchronization, native app lock and service disaster recovery are incomplete. Manual encrypted backup/export is implemented; native restore verification remains pending.

## Report privately

Use [GitHub private vulnerability reporting](https://github.com/maijamalhoon/Hisaab/security/advisories/new). Do not post financial records, tokens, encryption keys, private backups or exploit details in a public issue.

Include the affected version/commit, platform, synthetic reproduction and expected/observed behaviour. No response-time guarantee or bug bounty is currently offered.

## Current boundaries

The enabled alpha uses encrypted local SQLite and platform-protected key storage. This is not end-to-end encryption or a guarantee against a compromised device.

The authorized Supabase foundation is applied with enforced RLS/session checks. Incomplete financial RPCs are denied to clients. The custom app-lock scaffold is unused and canonical synchronization is not connected. These are not production-approved features. See [current progress](docs/delivery/alpha-progress.md), [security/recovery design](docs/architecture/security-recovery.md) and [remaining validation](docs/feasibility/README.md).

Debug APKs are for personal testing. Production signing and public release readiness are separate gates.
