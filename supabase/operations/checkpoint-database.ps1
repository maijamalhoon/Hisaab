#requires -Version 7.0
[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$PostgresBin,[string]$ArchiveFile,[switch]$DeployReviewed)
$ErrorActionPreference='Stop'
$directory=Join-Path $env:LOCALAPPDATA 'Hisaab\Operations'
$keyFile=Join-Path $directory 'hisaab-database-checkpoint-key-v1.dpapi.json'
$secure=$null; $keySecure=$null; $ptr=[IntPtr]::Zero; $keyPtr=[IntPtr]::Zero; $child=$null
$plain=$null; $keyPlain=$null; $inputJson=$null
try {
  if (-not (Test-Path -LiteralPath $directory) -or
      ((Get-Item -LiteralPath $directory).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Protected directory required.' }
  $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User
  $acl=Get-Acl -LiteralPath $directory
  if (-not $acl.AreAccessRulesProtected -or $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -ne $sid.Value) { throw 'Owner-only directory required.' }
  foreach($rule in $acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])) {
    if ($rule.IdentityReference.Value -ne $sid.Value -or $rule.AccessControlType -ne 'Allow') { throw 'Unexpected access.' }
  }
  $credentialFile=Join-Path $directory 'hisaab-database-operator-v1.dpapi.json'
  if ((Get-Item -LiteralPath $credentialFile).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Unexpected credential path.' }
  $credential=Get-Content -LiteralPath $credentialFile -Raw | ConvertFrom-Json
  if ($credential.format -ne 'hisaab-database-operator-dpapi-v1' -or $credential.projectId -ne 'dbabgqndqrfsjusljmmo') { throw 'Wrong identity.' }
  $secure=ConvertTo-SecureString $credential.passwordDpapi
  if($DeployReviewed -and -not $ArchiveFile) { throw 'Explicit verified archive required.' }
  if (-not (Test-Path -LiteralPath $keyFile)) {
    if ($ArchiveFile) { throw 'Existing checkpoint key required.' }
    if (@(Get-ChildItem -LiteralPath $directory -Filter 'database-checkpoint-*.hisaab-database' -File).Count) {
      throw 'Missing existing checkpoint key. Preserve encrypted copies.'
    }
    $keySecure=ConvertTo-SecureString ([Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32)).ToLowerInvariant()) -AsPlainText -Force
    $saved=@{format='hisaab-database-checkpoint-key-dpapi-v1';projectId='dbabgqndqrfsjusljmmo';keyDpapi=ConvertFrom-SecureString $keySecure}
    $stream=[IO.File]::Open($keyFile,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try { $bytes=[Text.UTF8Encoding]::new($false).GetBytes(($saved | ConvertTo-Json -Compress)); $stream.Write($bytes); $stream.Flush($true) }
    finally { $stream.Dispose() }
    $keySecure.Dispose(); $keySecure=$null
  }
  if ((Get-Item -LiteralPath $keyFile).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Unexpected key path.' }
  $saved=Get-Content -LiteralPath $keyFile -Raw | ConvertFrom-Json
  if ($saved.format -ne 'hisaab-database-checkpoint-key-dpapi-v1' -or $saved.projectId -ne $credential.projectId) { throw 'Wrong key identity.' }
  $keySecure=ConvertTo-SecureString $saved.keyDpapi
  $ptr=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
  $keyPtr=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($keySecure)
  $plain=[Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
  $keyPlain=[Runtime.InteropServices.Marshal]::PtrToStringBSTR($keyPtr)
  $inputJson=@{projectId=$credential.projectId;password=$plain;key=$keyPlain;directory=$directory;postgresBin=[IO.Path]::GetFullPath($PostgresBin);archiveFile=$ArchiveFile;deployReviewed=[bool]$DeployReviewed} | ConvertTo-Json -Compress
  $start=[Diagnostics.ProcessStartInfo]::new()
  $start.FileName=(Get-Command node).Source
  $start.ArgumentList.Add((Join-Path $PSScriptRoot 'checkpoint-database.mjs'))
  $start.UseShellExecute=$false; $start.CreateNoWindow=$true
  $start.RedirectStandardInput=$true; $start.RedirectStandardOutput=$true; $start.RedirectStandardError=$true
  $null=$start.Environment.Remove('NODE_OPTIONS'); $null=$start.Environment.Remove('NODE_DEBUG')
  $child=[Diagnostics.Process]::Start($start)
  $out=$child.StandardOutput.ReadToEndAsync(); $err=$child.StandardError.ReadToEndAsync()
  $child.StandardInput.WriteLine($inputJson); $child.StandardInput.Close()
  if (-not $child.WaitForExit(180000)) { $child.Kill($true); throw 'Checkpoint timed out.' }
  $report=$out.GetAwaiter().GetResult() | ConvertFrom-Json
  if ($report.status -eq 'database-checkpoint-failed' -and
      $report.phase -in @('input','connection','capture','encrypted-copy','rehearsal','receipt','reviewed-migration')) {
    Write-Host ('Checkpoint stopped at: ' + $report.phase)
  }
  $expectedStatus=if($DeployReviewed){'verified-database-rollout'}else{'verified-database-checkpoint'}
  if ($child.ExitCode -ne 0 -or $report.status -ne $expectedStatus) { throw 'Checkpoint failed.' }
  $report | ConvertTo-Json -Depth 8
} catch {
  Write-Host 'Database checkpoint stopped. Existing keys and encrypted copies are preserved; no secret is printed.'
  exit 1
} finally {
  if ($ptr -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
  if ($keyPtr -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($keyPtr) }
  if ($secure) { $secure.Dispose() }; if ($keySecure) { $keySecure.Dispose() }; if ($child) { $child.Dispose() }
  $plain=$null; $keyPlain=$null; $inputJson=$null
}
