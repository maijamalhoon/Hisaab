#requires -Version 7.0
[CmdletBinding()]
param([Parameter(Mandatory=$true)][string]$B2ReceiptFile,[switch]$ValidateOnly,[switch]$VerifyArchive)
$ErrorActionPreference='Stop'
$held=[Collections.Generic.List[Security.SecureString]]::new()
$pointers=[Collections.Generic.List[IntPtr]]::new()
$child=$null;$json=$null;$config=$null;$control=$null
# This deploys existing backup-scoped material only. It never provisions a DB
# role, reads a DB/operator password, or recreates the blocked database helper.
function Read-ScopedEnvelope([string]$File,[string]$Format) {
  $item=Get-Item -LiteralPath $File
  if(($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $item.Length -gt 65536){throw 'Unexpected scoped credential file.'}
  $value=Get-Content -LiteralPath $File -Raw | ConvertFrom-Json
  if($value.format -ne $Format){throw 'Unexpected scoped credential format.'}
  return $value
}
function Open-ScopedText([string]$Ciphertext) {
  $secure=ConvertTo-SecureString $Ciphertext;$held.Add($secure)
  $pointer=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure);$pointers.Add($pointer)
  return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer)
}
try {
  if($ValidateOnly -and $VerifyArchive){throw 'Select one operation.'}
  $directory=[IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'Hisaab\Operations'))
  if((Get-Item -LiteralPath $directory).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Unexpected operations directory.'}
  $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User;$acl=Get-Acl -LiteralPath $directory
  if(-not $acl.AreAccessRulesProtected -or $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -ne $sid.Value){throw 'Owner-only operations directory required.'}
  foreach($rule in $acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])) {
    if($rule.IdentityReference.Value -ne $sid.Value -or $rule.AccessControlType -ne 'Allow'){throw 'Unexpected operations access.'}
  }
  $escrowFile=Join-Path $directory 'owner-recovery-note.receipt.json'
  if((Get-Item -LiteralPath $escrowFile).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Unexpected owner receipt.'}
  $escrow=Get-Content -LiteralPath $escrowFile -Raw|ConvertFrom-Json
  if($escrow.format -ne 'hisaab-owner-recovery-note-receipt-v1' -or $escrow.status -ne 'owner-note-readback-verified' -or
    $escrow.projectId -ne 'dbabgqndqrfsjusljmmo' -or $escrow.registryId -ne '656a2090-8e8a-440e-83a9-cf3127cc5a66' -or
    $escrow.independentSaveOwnerAttested -ne $true){throw 'Verified independent owner save required.'}
  $receiptPath=[IO.Path]::GetFullPath($B2ReceiptFile)
  if([IO.Path]::GetDirectoryName($receiptPath) -ne $directory -or [IO.Path]::GetFileName($receiptPath) -notmatch '^hisaab-archive-writer-[a-f0-9]{12}\.receipt\.json$') {throw 'Explicit scoped writer receipt required.'}
  if((Get-Item -LiteralPath $receiptPath).Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Unexpected receipt path.'}
  $receipt=Get-Content -LiteralPath $receiptPath -Raw | ConvertFrom-Json
  if($receipt.status -ne 'created-scope-verified' -or $receipt.role -ne 'writer' -or
    $receipt.request.accountId -ne '69a1f9a5824a' -or @($receipt.request.bucketIds).Count -ne 1 -or
    $receipt.request.bucketIds[0] -ne '56292af1efb93aa5a822041a' -or $receipt.request.namePrefix -ne 'hisaab/dbabgqndqrfsjusljmmo/' -or
    $receipt.expirationTimestamp -le [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()){throw 'Unverified writer scope.'}
  $b2=Read-ScopedEnvelope ($receiptPath.Replace('.receipt.json','.dpapi.json')) 'hisaab-b2-credential-dpapi-v1'
  if($b2.keyId -ne $receipt.keyId -or $b2.role -ne 'writer' -or $b2.accountId -ne $receipt.request.accountId -or
    $b2.bucketId -ne $receipt.request.bucketIds[0] -or $b2.recoveryId -ne 'dbabgqndqrfsjusljmmo' -or
    $b2.namePrefix -ne $receipt.request.namePrefix -or $b2.expirationTimestamp -ne $receipt.expirationTimestamp){throw 'Scoped writer identity mismatch.'}
  $envelope=Read-ScopedEnvelope (Join-Path $directory 'hisaab-control-v1.dpapi.json') 'hisaab-control-dpapi-v1'
  $control=Open-ScopedText $envelope.encryptedSecrets | ConvertFrom-Json
  if($control.format -ne 'hisaab-control-keys-v1' -or $control.recoveryId -ne 'dbabgqndqrfsjusljmmo' -or
    $control.registryId -ne '656a2090-8e8a-440e-83a9-cf3127cc5a66' -or $control.endpoint -ne 'https://hisaab-control.jamalarain186.workers.dev'){throw 'Unexpected control identity.'}
  $archive=Read-ScopedEnvelope (Join-Path $directory 'hisaab-service-archive-key-v1.dpapi.json') 'hisaab-service-archive-key-dpapi-v1'
  if($archive.projectId -ne 'dbabgqndqrfsjusljmmo'){throw 'Unexpected archive identity.'}
  # Select archive role only. Edge/monitor/operator tokens do not enter the child.
  $config=@{format='hisaab-capture-settings-v1';recoveryId=$control.recoveryId;registryId=$control.registryId;endpoint=$control.endpoint;
    archiveToken=$control.tokens.archive;revocationKey=$control.revocationKey;archiveKey=Open-ScopedText $archive.keyDpapi;
    b2=@{accountId=$b2.accountId;bucketId=$b2.bucketId;keyId=$b2.keyId;applicationKey=Open-ScopedText $b2.applicationKeyDpapi;
      prefix=$b2.namePrefix;expiresAt=[long]$b2.expirationTimestamp}}
  $control=$null;$json=$config|ConvertTo-Json -Depth 4 -Compress
  $start=[Diagnostics.ProcessStartInfo]::new();$start.FileName=(Get-Command node).Source
  $start.ArgumentList.Add((Join-Path $PSScriptRoot 'capture-settings-cli.mjs'))
  if($ValidateOnly){$start.ArgumentList.Add('--validate')}
  if($VerifyArchive){$start.ArgumentList.Add('--verify')}
  $start.UseShellExecute=$false;$start.CreateNoWindow=$true
  $start.RedirectStandardInput=$true;$start.RedirectStandardOutput=$true;$start.RedirectStandardError=$true
  $null=$start.Environment.Remove('NODE_OPTIONS');$null=$start.Environment.Remove('NODE_DEBUG')
  $child=[Diagnostics.Process]::Start($start);$output=$child.StandardOutput.ReadToEndAsync();$errors=$child.StandardError.ReadToEndAsync()
  $child.StandardInput.Write($json);$child.StandardInput.Close()
  if(-not $child.WaitForExit(300000)){$child.Kill($true);throw 'Staging timed out.'}
  $report=$output.GetAwaiter().GetResult()|ConvertFrom-Json
  $expected=if($ValidateOnly){'capture-settings-input-verified'}elseif($VerifyArchive){'hosted-archive-full-verified'}else{'capture-settings-staged'}
  if($child.ExitCode -ne 0 -or $report.status -ne $expected){
    if($report.status -eq 'capture-settings-stopped' -and $report.phase -match '^(input|archive-verification|provider-staging|project|owner-password|provider-preflight|intent|readback|stage:[A-Z_]+|config-readback:(production|preview))$'){
      Write-Host ('Capture staging stopped at: '+$report.phase)
    }
    throw 'Staging failed.'
  }
  $report|ConvertTo-Json -Depth 4
}catch{Write-Host 'Capture staging stopped. Existing keys are preserved; no secret is printed. Do not change endpoint protection.';exit 1}
finally{
  foreach($pointer in $pointers){[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer)}
  foreach($secure in $held){$secure.Dispose()}
  if($child){$child.Dispose()};$json=$null;$config=$null;$control=$null
}
