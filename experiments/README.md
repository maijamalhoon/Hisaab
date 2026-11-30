# Feasibility experiments

These isolated experiments preserve evidence used for Hisaab's architecture. They are not production application modules.

| Experiment | Purpose | Recorded result |
| --- | --- | --- |
| [backend](backend/README.md) | Native PostgreSQL transactions, RLS, retries, conflicts and cursors | 11 checks passed |
| [security](security/README.md) | Synthetic software key-envelope mechanics | 23 checks passed; no native hardware-security claim |
| [mobile](mobile/README.md) | Drift/SQLite encryption, local atomicity, recovery and migrations | 9 desktop tests passed |

[Current app evidence](../docs/feasibility/README.md) is maintained separately. Reproduce an experiment when relevant to a changed assumption; do not equate old isolated results with a complete deployed system.

Runtime clusters, downloaded binaries, SDKs, dependency caches and real data are excluded from source control.
