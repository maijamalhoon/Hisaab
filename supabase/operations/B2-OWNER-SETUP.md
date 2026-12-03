# Owner-only B2 runtime credential setup

The bucket already exists and is private. Its account master credential must
not be deployed to a job, monitor, Edge function or mobile app. The dashboard's
coarse access presets do not let this workflow express every narrow capability
needed by the archive preflight. The operator script therefore creates one
explicitly scoped Native API v4 credential.

Review and preview without prompting, network access or credential files:

```powershell
./supabase/operations/provision-b2-key.ps1 -WhatIf
```

Then run interactively on the owner's Windows computer:

```powershell
./supabase/operations/provision-b2-key.ps1 -Role writer -Pause
```

The script is bound to account `69a1f9a5824a`, bucket
`56292af1efb93aa5a822041a` / `hisaab-dbabgqndqrfsjusljmmo-recovery`, and
prefix `hisaab/dbabgqndqrfsjusljmmo/`. It shows the exact request before asking
for the master **application key** through `Read-Host -AsSecureString`. Paste
only into that hidden local prompt, never chat, arguments, environment variables,
repository files or logs. The account ID is public metadata, not the secret.

The master is used only in memory to authenticate against the fixed official B2
API, inspect the existing private bucket and create one key. Redirects and
unexpected API destinations fail. No billing, bucket/privacy/retention changes,
uploads, downloads, account deletion or automatic credential deletion occurs.
No raw provider error or secret is printed.

Writer capabilities are `listBuckets`, `listFiles`, `readFiles`,
`readBucketRetentions`, `readBucketReplications`, `readBucketLifecycleRules`,
`readBucketEncryption`, `writeFiles`, `deleteFiles`. It has no key management,
retention bypass, file sharing or bucket configuration authority. `-Role reader`
creates a separate credential with the same scope and no write/delete rights.
Both expire after 90 days; deploy expiry alerts/rotation before relying on them.

The newly created key is saved under `%LOCALAPPDATA%\Hisaab\Operations\` in an
owner-only directory using Windows current-user/machine-bound DPAPI. No master
secret is persisted. The companion `.receipt.json` is non-secret: key ID,
requested scope, expiry and status. A returned scope mismatch is quarantined;
do not deploy it. A pending receipt following a lost acknowledgement means
inspect the named key in the dashboard before retrying; creation is not
idempotent and is never retried automatically.

DPAPI storage is a protected local handoff, not an independent recovery-key
backup. It cannot be moved to another Windows user/computer as plaintext config.
After configuring the intended host through a separate protected workflow,
verify runtime scope/readback and preserve an owner-controlled recovery path.
Never send the DPAPI file, password or secret to chat. These files are not
automatically loaded by an app or deployed anywhere.

Four Windows tests use synthetic B2 responses and real Windows DPAPI: no-effect
preview, writer/reader scope and encryption round trips, quarantined unexpected
rights, and a lost acknowledgement without retry/secret disclosure. They do not
use a live master key or establish hosted upload/deletion acceptance. Standard
public-repository Windows CI runs the same tests without provider credentials.
[GitHub standard public runners remain free](https://docs.github.com/en/billing/concepts/product-billing/github-actions).

Provider references: [key creation](https://www.backblaze.com/apidocs/b2-create-key),
[capabilities](https://www.backblaze.com/docs/cloud-storage-application-key-capabilities),
[bucket readback](https://www.backblaze.com/apidocs/b2-list-buckets).
