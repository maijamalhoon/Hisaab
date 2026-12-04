#requires -Version 7.0
[CmdletBinding()]
param([ValidateSet('prepare', 'install-hashes', 'install-edge', 'deploy-edge', 'install-health', 'install-health-smtp', 'probe', 'check-health', 'test-health-alert')][string]$Action = 'prepare')
$ErrorActionPreference = 'Stop'
$directory = Join-Path $env:LOCALAPPDATA 'Hisaab\Operations'
$file = Join-Path $directory 'hisaab-control-v1.dpapi.json'
$plain = $null; $secure = $null; $child = $null; $ptr = [IntPtr]::Zero
try {
  # Reuse the independently protected operations directory; never weaken ACLs.
  if (-not (Test-Path -LiteralPath $directory) -or
      ((Get-Item -LiteralPath $directory).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'Protected operations directory is required.'
  }
  $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User
  $acl = Get-Acl -LiteralPath $directory
  if (-not $acl.AreAccessRulesProtected -or
      $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -ne $sid.Value) {
    throw 'Owner-only ACL is required.'
  }
  foreach ($rule in $acl.GetAccessRules($true, $true, [Security.Principal.SecurityIdentifier])) {
    if ($rule.IdentityReference.Value -ne $sid.Value -or $rule.AccessControlType -ne 'Allow') {
      throw 'Unexpected operations directory access.'
    }
  }
  if (-not (Test-Path -LiteralPath $file)) {
    if ($Action -ne 'prepare') { throw 'Explicit preparation is required.' }
    $tokens = [ordered]@{}
    foreach ($role in @('edge','archive','monitor','operator')) {
      $tokens[$role] = [Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32)).ToLowerInvariant()
    }
    $payload = [ordered]@{
      format = 'hisaab-control-keys-v1'
      recoveryId = 'dbabgqndqrfsjusljmmo'
      registryId = '656a2090-8e8a-440e-83a9-cf3127cc5a66'
      endpoint = 'https://hisaab-control.jamalarain186.workers.dev'
      tokens = $tokens
      revocationKey = [Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32)).ToLowerInvariant()
    }
    $plain = $payload | ConvertTo-Json -Depth 4 -Compress
    $secure = ConvertTo-SecureString $plain -AsPlainText -Force
    $envelope = @{format='hisaab-control-dpapi-v1'; encryptedSecrets=ConvertFrom-SecureString $secure}
    # CreateNew makes concurrent/interrupted retries incapable of replacing keys.
    $stream = [IO.File]::Open($file, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
    try {
      $bytes = [Text.UTF8Encoding]::new($false).GetBytes(($envelope | ConvertTo-Json -Compress))
      $stream.Write($bytes); $stream.Flush($true)
    } finally { $stream.Dispose() }
    $secure.Dispose(); $secure = $null; $plain = $null; $payload = $null; $tokens = $null
  }
  if ((Get-Item -LiteralPath $file).Attributes -band [IO.FileAttributes]::ReparsePoint) {
    throw 'Unexpected protected file.'
  }
  $envelope = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
  if ($envelope.format -ne 'hisaab-control-dpapi-v1') { throw 'Unexpected protected format.' }
  $secure = ConvertTo-SecureString $envelope.encryptedSecrets
  $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
  $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
  if ($Action -eq 'install-health') {
    $archiveFile=Join-Path $directory 'hisaab-service-archive-key-v1.dpapi.json'
    if ((Get-Item -LiteralPath $archiveFile).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Unexpected archive key path.' }
    $archiveEnvelope=Get-Content -LiteralPath $archiveFile -Raw | ConvertFrom-Json
    if ($archiveEnvelope.format -ne 'hisaab-service-archive-key-dpapi-v1' -or
        $archiveEnvelope.projectId -ne 'dbabgqndqrfsjusljmmo') { throw 'Wrong archive key identity.' }
    $archiveSecure=ConvertTo-SecureString $archiveEnvelope.keyDpapi
    $archivePtr=[IntPtr]::Zero
    try {
      $archivePtr=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($archiveSecure)
      $healthInput=$plain | ConvertFrom-Json
      $healthInput | Add-Member -NotePropertyName archiveKey -NotePropertyValue ([Runtime.InteropServices.Marshal]::PtrToStringBSTR($archivePtr))
      $plain=$healthInput | ConvertTo-Json -Depth 5 -Compress
    } finally {
      if ($archivePtr -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($archivePtr) }
      $archiveSecure.Dispose(); $healthInput=$null
    }
  }
  if ($Action -eq 'install-health-smtp') {
    . (Join-Path $PSScriptRoot '../../supabase/operations/health-smtp-credentials.ps1')
    $smtpCredential=Read-PrivateHealthSmtpCredential
    $smtpInput=$plain | ConvertFrom-Json
    $smtpInput | Add-Member -NotePropertyName smtp -NotePropertyValue @{
      user=$smtpCredential.smtpUser;key=$smtpCredential.smtpKey;from=$smtpCredential.from;to=$smtpCredential.to
    }
    $plain=$smtpInput | ConvertTo-Json -Depth 5 -Compress
    $smtpInput=$null;$smtpCredential=$null
  }
  $start = [Diagnostics.ProcessStartInfo]::new()
  $start.FileName = (Get-Command node).Source
  $start.ArgumentList.Add((Join-Path $PSScriptRoot 'protected-control.mjs'))
  $start.ArgumentList.Add($Action)
  $start.WorkingDirectory = $PSScriptRoot
  $start.UseShellExecute = $false; $start.CreateNoWindow = $true
  $start.RedirectStandardInput = $true; $start.RedirectStandardOutput = $true; $start.RedirectStandardError = $true
  $null = $start.Environment.Remove('NODE_DEBUG'); $null = $start.Environment.Remove('NODE_OPTIONS')
  $start.Environment['WRANGLER_SEND_METRICS'] = 'false'
  $start.Environment['WRANGLER_LOG'] = 'error'
  $start.Environment['CLOUDFLARE_AUTH_USE_KEYRING'] = 'true'
  $child = [Diagnostics.Process]::Start($start)
  $output = $child.StandardOutput.ReadToEndAsync(); $errors = $child.StandardError.ReadToEndAsync()
  $child.StandardInput.WriteLine($plain); $child.StandardInput.Close()
  if (-not $child.WaitForExit(60000)) { $child.Kill($true); throw 'Control operation timed out.' }
  if ($child.ExitCode -ne 0) { throw 'Control operation failed.' }
  $report = $output.GetAwaiter().GetResult() | ConvertFrom-Json
  if ($report.status -notin @('protected-control-prepared','control-hashes-installed','edge-journal-secrets-installed','verified-edge-journal-deployment','verified-live-control','health-key-staged','health-smtp-staged','observed-live-health','health-alert-relay-accepted')) {
    throw 'Unexpected control result.'
  }
  $report | ConvertTo-Json -Depth 6
} catch {
  Write-Host 'Protected control operation stopped. Existing keys are preserved; no secret is printed.'
  exit 1
} finally {
  if ($ptr -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
  if ($secure) { $secure.Dispose() }
  if ($child) { $child.Dispose() }
  $plain = $null
}
