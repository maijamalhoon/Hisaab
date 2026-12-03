#requires -Version 7.0
[CmdletBinding()]
param([switch]$Pause)
$ErrorActionPreference = 'Stop'
$directory = Join-Path $env:LOCALAPPDATA 'Hisaab\Operations'
$file = Join-Path $directory 'hisaab-database-operator-v1.dpapi.json'
$statusFile = Join-Path $directory 'database-operator.status.json'
$secure = $null; $plain = $null; $inputJson = $null; $ptr = [IntPtr]::Zero; $child = $null
$step = 'verify protected directory'
$failure = $null
try {
  if (-not (Test-Path -LiteralPath $directory) -or
      ((Get-Item -LiteralPath $directory).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'Protected directory required.'
  }
  $sid = [Security.Principal.WindowsIdentity]::GetCurrent().User
  $acl = Get-Acl -LiteralPath $directory
  if (-not $acl.AreAccessRulesProtected -or
      $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -ne $sid.Value) {
    throw 'Owner-only directory required.'
  }
  foreach ($rule in $acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])) {
    if ($rule.IdentityReference.Value -ne $sid.Value -or $rule.AccessControlType -ne 'Allow') {
      throw 'Unexpected directory access.'
    }
  }
  $exists = Test-Path -LiteralPath $file
  if ($exists) {
    if ((Get-Item -LiteralPath $file).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Unexpected credential path.' }
    $saved = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
    if ($saved.format -ne 'hisaab-database-operator-dpapi-v1' -or
        $saved.projectId -ne 'dbabgqndqrfsjusljmmo') { throw 'Wrong credential identity.' }
    $secure = ConvertTo-SecureString $saved.passwordDpapi
  } else {
    $step = 'owner password entry'
    @{status='waiting-owner-password'; step=$step; processId=$PID} | ConvertTo-Json |
      Set-Content -LiteralPath $statusFile -Encoding utf8
    Write-Host 'Hisaab database operator setup'
    Write-Host 'Project: dbabgqndqrfsjusljmmo'
    Write-Host 'Destination: aws-0-ap-northeast-2.pooler.supabase.com:5432'
    Write-Host 'Only TLS-verified read-only checks now. No migration, reset, deployment or billing change.'
    Write-Host 'Enter the existing DATABASE password, not a Supabase login or B2 application key.'
    $secure = Read-Host 'Hisaab database password (hidden)' -AsSecureString
  }
  if ($secure.Length -eq 0) { throw 'Empty password.' }
  $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
  $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
  $inputJson = @{projectId='dbabgqndqrfsjusljmmo'; password=$plain} | ConvertTo-Json -Compress
  $step = 'TLS and read-only database verification'
  $start = [Diagnostics.ProcessStartInfo]::new()
  $start.FileName = (Get-Command node).Source
  $start.ArgumentList.Add((Join-Path $PSScriptRoot 'prepare-database.mjs'))
  $start.UseShellExecute=$false; $start.CreateNoWindow=$true
  $start.RedirectStandardInput=$true; $start.RedirectStandardOutput=$true; $start.RedirectStandardError=$true
  $null=$start.Environment.Remove('NODE_DEBUG'); $null=$start.Environment.Remove('NODE_OPTIONS')
  $child = [Diagnostics.Process]::Start($start)
  $out = $child.StandardOutput.ReadToEndAsync(); $err = $child.StandardError.ReadToEndAsync()
  $child.StandardInput.WriteLine($inputJson); $child.StandardInput.Close()
  if (-not $child.WaitForExit(45000)) { $child.Kill($true); throw 'Verification timed out.' }
  $report = $out.GetAwaiter().GetResult() | ConvertFrom-Json
  if ($report.status -eq 'database-operator-preflight-failed' -and
      $report.phase -in @('input','TLS configuration','TLS connection','read-only inventory','verification') -and
      $report.code -in @('invalid-input','authentication-rejected','inventory-permission',
        'migration-inventory-changed','tls-certificate','network','verification-failed')) {
    $failure = @{phase=$report.phase; code=$report.code}
  }
  if ($child.ExitCode -ne 0 -or $report.status -ne 'verified-database-operator' -or
      $report.projectId -ne 'dbabgqndqrfsjusljmmo') { throw 'Database verification failed.' }
  $step = 'save verified operator credential'
  if (-not $exists) {
    $envelope = @{format='hisaab-database-operator-dpapi-v1'; projectId='dbabgqndqrfsjusljmmo';
      passwordDpapi=ConvertFrom-SecureString $secure}
    $stream = [IO.File]::Open($file,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try {
      $bytes=[Text.UTF8Encoding]::new($false).GetBytes(($envelope | ConvertTo-Json -Compress))
      $stream.Write($bytes); $stream.Flush($true)
    } finally { $stream.Dispose() }
  }
  @{status='verified-and-protected'; step=$step; processId=$PID; verification=$report} |
    ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $statusFile -Encoding utf8
  Write-Host 'Verified. Operator credential is protected outside Git; runtime has not been configured.'
} catch {
  if (Test-Path -LiteralPath $directory) {
    @{status='stopped'; step=$step; processId=$PID; failure=$failure} | ConvertTo-Json |
      Set-Content -LiteralPath $statusFile -Encoding utf8
  }
  Write-Host ('Setup stopped at: ' + $step)
  if ($failure) { Write-Host ('Failure category: ' + $failure.code + ' (' + $failure.phase + ')') }
  Write-Host 'No secret is printed. Existing credentials and data are preserved.'
} finally {
  if ($ptr -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
  if ($secure) { $secure.Dispose() }; if ($child) { $child.Dispose() }
  $plain=$null; $inputJson=$null
}
if ($Pause) { $null=Read-Host 'Press Enter to close this window' }
