# Backend scaffold

This directory preserves an **unapplied, unvalidated backend scaffold** for the planned PostgreSQL/managed-identity architecture. It is not connected to the local alpha and is not approved for deployment with real records.

The migration needs dedicated identity/session, privilege/RLS, command-compatibility, sync/paging, recovery and deletion tests. The standalone actor fallback is test infrastructure, not a substitute for verified server identity.

Do not deploy it merely because it is in a migrations directory. Follow the [system design](../docs/architecture/system-design.md), [security model](../docs/architecture/security-recovery.md) and [remaining acceptance gates](../docs/feasibility/README.md).

No cloud project or paid service is provisioned by this repository.
