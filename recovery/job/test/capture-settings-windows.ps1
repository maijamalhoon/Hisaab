param($Target)
$ErrorActionPreference='Stop'
$directory=Join-Path $env:LOCALAPPDATA 'Hisaab\Operations'
$null=New-Item -ItemType Directory -Path $directory -Force
$sid=[Security.Principal.WindowsIdentity]::GetCurrent().User;$acl=Get-Acl -LiteralPath $directory
$acl.SetAccessRuleProtection($true,$false)
foreach($rule in @($acl.GetAccessRules($true,$false,[Security.Principal.SecurityIdentifier]))){$null=$acl.RemoveAccessRuleSpecific($rule)}
$acl.SetOwner($sid);$acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new($sid,'FullControl','ContainerInherit, ObjectInherit','None','Allow'))
Set-Acl -LiteralPath $directory -AclObject $acl
function Protect([string]$Value) {
  $secure=ConvertTo-SecureString $Value -AsPlainText -Force
  try{return ConvertFrom-SecureString $secure}finally{$secure.Dispose()}
}
function Save([string]$Name,$Value){$Value|ConvertTo-Json -Depth 5|Set-Content -LiteralPath (Join-Path $directory $Name) -Encoding utf8}
$expiry=[DateTimeOffset]::UtcNow.AddDays(1).ToUnixTimeMilliseconds()
$control=@{format='hisaab-control-keys-v1';recoveryId='dbabgqndqrfsjusljmmo';registryId='656a2090-8e8a-440e-83a9-cf3127cc5a66';endpoint='https://hisaab-control.jamalarain186.workers.dev';
  revocationKey=('b'*64);tokens=@{archive=('c'*64);operator='operator-must-not-enter-child';edge='edge-must-not-enter-child';monitor='monitor-must-not-enter-child'}}
Save 'hisaab-control-v1.dpapi.json' @{format='hisaab-control-dpapi-v1';encryptedSecrets=Protect ($control|ConvertTo-Json -Depth 4 -Compress)}
Save 'hisaab-service-archive-key-v1.dpapi.json' @{format='hisaab-service-archive-key-dpapi-v1';projectId='dbabgqndqrfsjusljmmo';keyDpapi=Protect ('a'*64)}
Save 'owner-recovery-note.receipt.json' @{format='hisaab-owner-recovery-note-receipt-v1';status='owner-note-readback-verified';projectId='dbabgqndqrfsjusljmmo';registryId='656a2090-8e8a-440e-83a9-cf3127cc5a66';independentSaveOwnerAttested=$true}
$receipt=@{status='created-scope-verified';role='writer';keyId='synthetic-writer';expirationTimestamp=$expiry;
  request=@{accountId='69a1f9a5824a';bucketIds=@('56292af1efb93aa5a822041a');namePrefix='hisaab/dbabgqndqrfsjusljmmo/'}}
$receiptName='hisaab-archive-writer-0123456789ab.receipt.json'
Save $receiptName $receipt
Save 'hisaab-archive-writer-0123456789ab.dpapi.json' @{format='hisaab-b2-credential-dpapi-v1';role='writer';keyId=$receipt.keyId;accountId=$receipt.request.accountId;bucketId=$receipt.request.bucketIds[0];
  recoveryId='dbabgqndqrfsjusljmmo';namePrefix=$receipt.request.namePrefix;expirationTimestamp=$expiry;applicationKeyDpapi=Protect 'synthetic-private-b2-writer-key'}
$files=@('hisaab-control-v1.dpapi.json','hisaab-service-archive-key-v1.dpapi.json','hisaab-archive-writer-0123456789ab.dpapi.json')
$hashes=@{};foreach($name in $files){$hashes[$name]=(Get-FileHash -LiteralPath (Join-Path $directory $name)).Hash}
$result=& (Get-Command pwsh).Source -NoProfile -NonInteractive -File $Target -B2ReceiptFile (Join-Path $directory $receiptName) -ValidateOnly
if($LASTEXITCODE -ne 0){throw 'Scoped validation failed'}
$report=($result -join "`n")|ConvertFrom-Json
if($report.status -ne 'capture-settings-input-verified' -or $report.providerContacted -ne $false){throw 'Unexpected scoped validation'}
if(($result -join '').Contains('synthetic-private') -or ($result -join '').Contains('must-not-enter-child')){throw 'Private material escaped'}
$receipt.request.namePrefix='foreign/';Save $receiptName $receipt
$rejected=& (Get-Command pwsh).Source -NoProfile -NonInteractive -File $Target -B2ReceiptFile (Join-Path $directory $receiptName) -ValidateOnly
if($LASTEXITCODE -ne 1 -or ($rejected -join '').Contains('synthetic-private')){throw 'Wrong scope was not safely rejected'}
foreach($name in $files){if((Get-FileHash -LiteralPath (Join-Path $directory $name)).Hash -ne $hashes[$name]){throw 'Existing scoped material changed'}}
Write-Output 'PASS scoped DPAPI staging validation without operator credentials or provider contact'
