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

Use PowerShell 7 or newer. B2 Native requires its opaque token as the raw
Authorization header; that value can fail .NET's standards-defined scheme
parser before an HTTP request is sent. The helper bounds the token and rejects
all whitespace/control characters, then uses `-SkipHeaderValidation` for the
two fixed native API calls only. Content type is a fixed JSON constant. HTTPS,
certificate validation, redirect rejection and account/bucket scope checks stay
enabled. The colon/padding-token parser failure is reproduced with the actual
.NET header parser in tests; no real token is read by a test.
[PowerShell header behavior](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.utility/invoke-restmethod?view=powershell-7.5#example-7-skipping-header-validation),
[B2 native authorization](https://www.backblaze.com/apidocs/b2-authorize-account).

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

Each run also writes a non-secret `setup-*.status.json` recording its current
step and final status, plus an allowlisted HTTP/error code on failure. It never
records entered input, authorization headers or raw provider errors. Empty input
and a pasted public key ID are rejected before any network call. This makes a
closed prompt diagnosable without asking the owner to remember its console text.

An existing protected directory is verified for the current owner's SID, full
inheritable access and absence of other principals before reuse. It is not
rewritten merely to reapply the same ACL. When protection is needed, only the
existing DACL/owner is changed and verified. This avoids requesting audit/SACL
privileges on an already-protected folder; administrator elevation and weaker
permissions are not required.

DPAPI storage is a protected local handoff, not an independent recovery-key
backup. It cannot be moved to another Windows user/computer as plaintext config.
After configuring the intended host through a separate protected workflow,
verify runtime scope/readback and preserve an owner-controlled recovery path.
Never send the DPAPI file, password or secret to chat. These files are not
automatically loaded by an app or deployed anywhere.

Read-only verification uses `inspect-b2.ps1 -ReceiptFile <non-secret-receipt>`.
It validates the protected receipt/path/role, opens the scoped DPAPI credential,
and sends it to `inspect-b2.mjs` over an anonymous local pipe. No secret appears
in arguments, environment variables or a plaintext temporary file. The real
adapter checks live authorization and bucket settings; output contains only
configuration and fixed diagnostic booleans/codes/source line numbers. This
command never uploads/deletes/reads financial objects. A successful result is
private-access/configuration proof, not archive/retention/RPO acceptance.

The explicit Probe switch performs a bounded disposable encrypted test with its
own fresh random name/content, never a caller-supplied financial archive. It
records a non-secret intent before upload, creates two versions and one hide
marker, authenticates both exact-ID downloads, deletes only those known exact
versions and inventories again. A lost acknowledgement stops without retry;
the named intent is preserved. Inventory mode is read-only and reports total
upload/hide/unfinished version counts without record content. Ordinary inspection
remains read-only. This does not bypass fresh production archive retention.

Eight Windows tests use synthetic B2 responses and real Windows DPAPI: no-effect
preview, writer/reader scope and encryption round trips, quarantined unexpected
rights, lost acknowledgement without retry/secret disclosure, and diagnostic
statuses for empty input/public key IDs, and safe reuse of a protected folder.
Bucket preflight records only field-match booleans/count and an exception class;
its tests reject wrong/missing bucket identity, ownership and public access before
key creation. No response body, token or entered secret is recorded.
Native authorization control characters are rejected before another request.
They do not
use a live master key or establish hosted upload/deletion acceptance. Standard
public-repository Windows CI runs the same tests without provider credentials.
[GitHub standard public runners remain free](https://docs.github.com/en/billing/concepts/product-billing/github-actions).

Provider references: [key creation](https://www.backblaze.com/apidocs/b2-create-key),
[capabilities](https://www.backblaze.com/docs/cloud-storage-application-key-capabilities),
[bucket readback](https://www.backblaze.com/apidocs/b2-list-buckets).
