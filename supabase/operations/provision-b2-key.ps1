#requires -Version 7.0
[CmdletBinding(SupportsShouldProcess = $true)]
param(
  [ValidateSet('writer', 'reader')][string]$Role = 'writer',
  [ValidatePattern('^([a-z0-9-]{1,64})?$')][string]$CredentialSubdirectory = '',
  [switch]$Pause
)

# Run interactively as the owner. Master secret is read without echo, used only
# against the fixed B2 API, and never saved. A newly scoped credential is saved
# with Windows user/machine-bound DPAPI outside the repository. No billing API.
$ErrorActionPreference = 'Stop'
$expectedAccount = '69a1f9a5824a'
$expectedBucket = '56292af1efb93aa5a822041a'
$expectedName = 'hisaab-dbabgqndqrfsjusljmmo-recovery'
$expectedPrefix = 'hisaab/dbabgqndqrfsjusljmmo/'
$capabilities = @(
  'listBuckets', 'listFiles', 'readFiles', 'readBucketRetentions',
  'readBucketReplications', 'readBucketLifecycleRules', 'readBucketEncryption'
)
if ($Role -eq 'writer') { $capabilities += @('writeFiles', 'deleteFiles') }
$taskId = [guid]::NewGuid().ToString('N')
$keyName = 'hisaab-archive-' + $Role + '-' + $taskId.Substring(0, 12)
$keyRequest = [ordered]@{
  accountId = $expectedAccount
  bucketIds = @($expectedBucket)
  namePrefix = $expectedPrefix
  capabilities = $capabilities
  keyName = $keyName
  validDurationInSeconds = 90 * 24 * 60 * 60
}

Write-Host ('Create ' + $Role + ' credential for bucket ' + $expectedName)
Write-Host ('File prefix: ' + $expectedPrefix)
Write-Host ('Capabilities: ' + ($capabilities -join ', '))
Write-Host 'Expires in 90 days. No bucket, payment, retention or account changes.'
if (-not $PSCmdlet.ShouldProcess($expectedName, 'Create one scoped B2 application key')) {
  $keyRequest | ConvertTo-Json -Depth 5
  return
}

$privateDirectory = Join-Path $env:LOCALAPPDATA 'Hisaab\Operations'
if ($CredentialSubdirectory) { $privateDirectory = Join-Path $privateDirectory $CredentialSubdirectory }
$privateFile = Join-Path $privateDirectory ($keyName + '.dpapi.json')
$receiptFile = Join-Path $privateDirectory ($keyName + '.receipt.json')
$statusFile = Join-Path $privateDirectory ('setup-' + $taskId + '.status.json')
$step = 'prepare protected destination'
$failureCode = $null
$httpStatus = $null
$exceptionType = $null
$bucketCheck = $null
function Write-SetupStatus([string]$State) {
  $status = [ordered]@{
    status = $State; step = $step; role = $Role; keyName = $keyName
    processId = $PID
    updatedAtUtc = [DateTime]::UtcNow.ToString('o')
    httpStatus = $httpStatus; failureCode = $failureCode; receiptFile = $receiptFile
    exceptionType = $exceptionType; bucketCheck = $bucketCheck
  }
  [IO.File]::WriteAllText($statusFile, ($status | ConvertTo-Json -Depth 4), [Text.UTF8Encoding]::new($false))
}
function Test-OwnerOnlyDirectory([string]$Directory, [Security.Principal.SecurityIdentifier]$Sid) {
  $acl = Get-Acl -LiteralPath $Directory
  if (-not $acl.AreAccessRulesProtected -or
    $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -ne $Sid.Value) { return $false }
  $rules = @($acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier]))
  $fullInheritedAccess = $false
  foreach ($rule in $rules) {
    if ($rule.IdentityReference.Value -ne $Sid.Value -or $rule.AccessControlType -ne 'Allow') { return $false }
    if (($rule.FileSystemRights -band [Security.AccessControl.FileSystemRights]::FullControl) -eq
        [Security.AccessControl.FileSystemRights]::FullControl -and
      ($rule.InheritanceFlags -band [Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit') -eq
        [Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit' -and
      $rule.PropagationFlags -eq 'None') { $fullInheritedAccess = $true }
  }
  return $fullInheritedAccess
}
$masterSecret = $null
$masterPlain = $null
$basic = $null
$authorization = $null
$created = $null
$createdSecure = $null
$bstr = [IntPtr]::Zero
try {
  foreach ($candidate in @((Join-Path $env:LOCALAPPDATA 'Hisaab'), $privateDirectory)) {
    if (-not (Test-Path -LiteralPath $candidate)) {
      $null = New-Item -ItemType Directory -Path $candidate
    }
    if ((Get-Item -LiteralPath $candidate).Attributes -band [IO.FileAttributes]::ReparsePoint) {
      throw 'Protected directory cannot be a reparse point.'
    }
  }
  $ownerSid = [Security.Principal.WindowsIdentity]::GetCurrent().User
  if (-not (Test-OwnerOnlyDirectory $privateDirectory $ownerSid)) {
    # Modify only the existing DACL/owner. Replacing a fresh descriptor on an
    # already-protected folder can unnecessarily request SeSecurityPrivilege.
    $directoryAcl = Get-Acl -LiteralPath $privateDirectory
    $directoryAcl.SetAccessRuleProtection($true, $false)
    foreach ($rule in @($directoryAcl.GetAccessRules($true, $false, [Security.Principal.SecurityIdentifier]))) {
      $null = $directoryAcl.RemoveAccessRuleSpecific($rule)
    }
    if ($directoryAcl.GetOwner([Security.Principal.SecurityIdentifier]).Value -ne $ownerSid.Value) {
      $directoryAcl.SetOwner($ownerSid)
    }
    $inheritance = [Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit'
    $directoryAcl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new(
      $ownerSid, 'FullControl', $inheritance, 'None', 'Allow'
    ))
    Set-Acl -LiteralPath $privateDirectory -AclObject $directoryAcl
  }
  if (-not (Test-OwnerOnlyDirectory $privateDirectory $ownerSid)) {
    throw 'Owner-only directory permissions could not be verified.'
  }

  if ($Pause) {
    try { $Host.UI.RawUI.WindowTitle = 'Hisaab B2 Private Setup' } catch { }
  }
  $step = 'read owner application key'
  Write-SetupStatus 'awaiting-owner'
  Write-Host 'Paste the SECRET applicationKey, not keyID or the words Master Application Key.'
  Write-Host 'Input is hidden. Paste first, then press Enter.'
  $masterSecret = Read-Host 'Paste master APPLICATION KEY here (hidden, never chat)' -AsSecureString
  if ($masterSecret.Length -lt 10) {
    $failureCode = 'missing-secret'
    Write-Host 'No secret key was entered. Paste the secret applicationKey before pressing Enter.'
    throw 'Missing credential.'
  }
  $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($masterSecret)
  $masterPlain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr).Trim()
  if ($masterPlain -eq $expectedAccount) {
    $failureCode = 'key-id-entered'
    Write-Host 'That is the public keyID. The secret applicationKey is required instead.'
    throw 'Key ID is not a secret.'
  }
  $step = 'authenticate owner with B2'
  Write-SetupStatus 'running'
  $basic = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($expectedAccount + ':' + $masterPlain))
  $authorization = Invoke-RestMethod -Method Get -MaximumRedirection 0 -TimeoutSec 30 `
    -Uri 'https://api.backblazeb2.com/b2api/v4/b2_authorize_account' `
    -Headers @{ Authorization = 'Basic ' + $basic }
  if ($authorization.accountId -ne $expectedAccount -or
    $authorization.apiInfo.storageApi.allowed.capabilities -notcontains 'writeKeys') {
    throw 'Owner account or key-management capability mismatch.'
  }
  $api = [uri]$authorization.apiInfo.storageApi.apiUrl
  if ($api.Scheme -ne 'https' -or $api.Host -notmatch '^api[0-9]+\.backblazeb2\.com$' -or
    -not $api.IsDefaultPort -or $api.UserInfo -or $api.Query -or $api.Fragment -or
    $api.AbsolutePath -ne '/') { throw 'Unexpected provider API destination.' }
  # B2 Native uses the opaque token verbatim, not Bearer. Colons/padding in
  # provider tokens can fail .NET's Authorization-scheme parser before HTTP.
  # Permit that provider-defined syntax only after forbidding all whitespace/
  # control characters and bounding the value. TLS/redirect checks stay on.
  $nativeToken = $authorization.authorizationToken
  if ($nativeToken -isnot [string] -or $nativeToken.Length -gt 16384 -or
    $nativeToken -notmatch '^[\x21-\x7e]+$') {
    $failureCode = 'invalid-native-token'
    throw 'Unsafe native token header.'
  }
  $headers = @{ Authorization = $nativeToken }
  $step = 'verify existing private bucket'
  Write-SetupStatus 'running'
  $buckets = Invoke-RestMethod -Method Post -MaximumRedirection 0 -TimeoutSec 30 `
    -Uri ([uri]::new($api, '/b2api/v4/b2_list_buckets')) -Headers $headers -SkipHeaderValidation `
    -ContentType 'application/json' `
    -Body (@{ accountId = $expectedAccount; bucketId = $expectedBucket } | ConvertTo-Json -Compress)
  $bucketRows = @($buckets.buckets)
  $bucketCheck = [ordered]@{
    count = $bucketRows.Count
    idMatches = $bucketRows.Count -eq 1 -and $bucketRows[0].bucketId -eq $expectedBucket
    nameMatches = $bucketRows.Count -eq 1 -and $bucketRows[0].bucketName -eq $expectedName
    accountMatches = $bucketRows.Count -eq 1 -and $bucketRows[0].accountId -eq $expectedAccount
    isPrivate = $bucketRows.Count -eq 1 -and $bucketRows[0].bucketType -eq 'allPrivate'
  }
  if ($bucketCheck.count -ne 1) { $failureCode = 'bucket-count-mismatch' }
  elseif (-not $bucketCheck.idMatches) { $failureCode = 'bucket-id-mismatch' }
  elseif (-not $bucketCheck.nameMatches) { $failureCode = 'bucket-name-mismatch' }
  elseif (-not $bucketCheck.accountMatches) { $failureCode = 'bucket-account-mismatch' }
  elseif (-not $bucketCheck.isPrivate) { $failureCode = 'bucket-not-private' }
  if ($failureCode) { throw 'Bucket identity/privacy mismatch.' }

  # Save a non-secret intent BEFORE the non-idempotent create. A lost response
  # leaves this named pending receipt for operator inventory; never auto-retry.
  $step = 'record creation intent'
  $receipt = [ordered]@{ status = 'pending'; role = $Role; request = $keyRequest }
  [IO.File]::WriteAllText($receiptFile, ($receipt | ConvertTo-Json -Depth 8), [Text.UTF8Encoding]::new($false))
  $step = 'create scoped application key (do not retry automatically)'
  Write-SetupStatus 'running'
  $created = Invoke-RestMethod -Method Post -MaximumRedirection 0 -TimeoutSec 30 `
    -Uri ([uri]::new($api, '/b2api/v4/b2_create_key')) -Headers $headers -SkipHeaderValidation `
    -ContentType 'application/json' -Body ($keyRequest | ConvertTo-Json -Depth 5 -Compress)
  if (-not $created.applicationKey -or -not $created.applicationKeyId) { throw 'Missing new key.' }

  # Preserve a returned credential even on a scope mismatch, but mark it
  # quarantined until explicit review. It must not be deployed on that path.
  $step = 'protect new credential with Windows DPAPI'
  $createdSecure = ConvertTo-SecureString -String $created.applicationKey -AsPlainText -Force
  $protected = [ordered]@{
    format = 'hisaab-b2-credential-dpapi-v1'
    keyId = $created.applicationKeyId
    applicationKeyDpapi = ConvertFrom-SecureString -SecureString $createdSecure
    role = $Role
    bucketId = $expectedBucket
    accountId = $expectedAccount
    recoveryId = 'dbabgqndqrfsjusljmmo'
    namePrefix = $expectedPrefix
    expirationTimestamp = $created.expirationTimestamp
  }
  $serialized = $protected | ConvertTo-Json -Depth 5
  $file = [IO.File]::Open($privateFile, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
  try {
    $data = [Text.Encoding]::UTF8.GetBytes($serialized)
    $file.Write($data, 0, $data.Length)
    $file.Flush($true)
  } finally { $file.Dispose() }

  $step = 'validate returned scope'
  $scopeDifference = @(Compare-Object @($capabilities | Sort-Object) @($created.capabilities | Sort-Object))
  $scopeMatches = $created.accountId -eq $expectedAccount -and
    @($created.bucketIds).Count -eq 1 -and $created.bucketIds[0] -eq $expectedBucket -and
    $created.namePrefix -eq $expectedPrefix -and $created.keyName -eq $keyName -and
    $scopeDifference.Count -eq 0 -and
    $created.expirationTimestamp -gt [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds() -and
    $created.expirationTimestamp -le [DateTimeOffset]::UtcNow.AddDays(90).AddMinutes(1).ToUnixTimeMilliseconds()
  $receipt.status = if ($scopeMatches) { 'created-scope-verified' } else { 'quarantined-scope-mismatch' }
  $receipt['keyId'] = $created.applicationKeyId
  $receipt['expirationTimestamp'] = $created.expirationTimestamp
  $receipt['credentialFile'] = $privateFile
  [IO.File]::WriteAllText($receiptFile, ($receipt | ConvertTo-Json -Depth 8), [Text.UTF8Encoding]::new($false))
  if (-not $scopeMatches) { throw 'Unexpected returned scope; credential quarantined.' }
  Write-SetupStatus 'created-scope-verified'
  Write-Host 'Scoped key created; secret saved with DPAPI outside Git. No upload or deployment performed.'
  Write-Host ('Non-secret receipt: ' + $receiptFile)
  Write-Host 'Keep the master credential private. This DPAPI copy requires this Windows user and computer.'
} catch {
  $exceptionType = $_.Exception.GetType().FullName
  Write-Host ('Setup stopped at: ' + $step) -ForegroundColor Red
  if ($_.Exception.Response -and $_.Exception.Response.StatusCode) {
    $httpStatus = [int]$_.Exception.Response.StatusCode
    Write-Host ('Provider HTTP status: ' + $httpStatus)
  }
  try {
    $providerCode = ($_.ErrorDetails.Message | ConvertFrom-Json).code
    if (@('bad_request', 'unauthorized', 'bad_auth_token', 'expired_auth_token',
      'bad_bucket_id', 'transaction_cap_exceeded') -contains $providerCode) {
      $failureCode = $providerCode
      Write-Host ('Provider error code: ' + $failureCode)
    }
  } catch { }
  if ($failureCode) { Write-Host ('Setup check: ' + $failureCode) }
  try { Write-SetupStatus 'failed' } catch { }
  Write-Host 'No secret is printed. If creation may have started, inspect its named pending receipt/key before retrying.'
  Write-Host ('Key name: ' + $keyName)
  Write-Host ('Receipt path: ' + $receiptFile)
  exit 1
} finally {
  if ($bstr -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
  if ($masterSecret) { $masterSecret.Dispose() }
  if ($createdSecure) { $createdSecure.Dispose() }
  $masterPlain = $null; $basic = $null; $authorization = $null; $headers = $null
  $nativeToken = $null
  $created = $null; $protected = $null; $serialized = $null
  if ($Pause) { $null = Read-Host 'Press Enter to close this window' }
}
