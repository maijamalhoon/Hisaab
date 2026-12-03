#requires -Version 7.0
[CmdletBinding()]
param([ValidateSet('Prepare','SaveAndVerify','VerifySavedNote','VerifyReceipt')][string]$Action='Prepare')
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'recovery-note-validation.ps1')
$directory=Join-Path $env:LOCALAPPDATA 'Hisaab\Operations'
$keyFile=Join-Path $directory 'hisaab-service-archive-key-v1.dpapi.json'
$receiptFile=Join-Path $directory 'owner-recovery-note.receipt.json'
$held=[Collections.Generic.List[Security.SecureString]]::new()
$pointers=[Collections.Generic.List[IntPtr]]::new()
$note=$null;$json=$null;$entered=$null;$pasted=$null;$exitCode=0
function Read-ProtectedText([string]$File,[string]$Format,[string]$Field) {
  if ((Get-Item -LiteralPath $File).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Unexpected protected path.' }
  $envelope=Get-Content -LiteralPath $File -Raw | ConvertFrom-Json
  if ($envelope.format -ne $Format) { throw 'Unexpected protected format.' }
  if ($envelope.projectId -and $envelope.projectId -ne 'dbabgqndqrfsjusljmmo') { throw 'Wrong protected identity.' }
  $secure=ConvertTo-SecureString $envelope.$Field
  $held.Add($secure)
  $pointer=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
  $pointers.Add($pointer)
  return [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer)
}
try {
  # Reveal cannot run through an agent/CI pipe or redirected console output.
  if ($Action -in @('SaveAndVerify','VerifySavedNote') -and
      ([Console]::IsOutputRedirected -or [Console]::IsInputRedirected -or
       [Console]::IsErrorRedirected -or $Host.Name -ne 'ConsoleHost')) {
    throw 'Owner interactive console required.'
  }
  if (-not (Test-Path -LiteralPath $directory) -or
      ((Get-Item -LiteralPath $directory).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Protected directory required.' }
  $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User
  $acl=Get-Acl -LiteralPath $directory
  if (-not $acl.AreAccessRulesProtected -or $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -ne $sid.Value) { throw 'Owner-only directory required.' }
  foreach($rule in $acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])) {
    if ($rule.IdentityReference.Value -ne $sid.Value -or $rule.AccessControlType -ne 'Allow') { throw 'Unexpected access.' }
  }
  if (-not (Test-Path -LiteralPath $keyFile)) {
    if ($Action -ne 'Prepare') { throw 'Explicit preparation required.' }
    # Never silently regenerate a key after any archive or earlier note receipt.
    if ((Test-Path -LiteralPath $receiptFile) -or
        @(Get-ChildItem -LiteralPath $directory -Filter 'service-archive-*.receipt.json' -File).Count) {
      throw 'Existing archive key missing. Preserve recovery evidence.'
    }
    $secure=ConvertTo-SecureString ([Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes(32)).ToLowerInvariant()) -AsPlainText -Force
    $held.Add($secure)
    $envelope=@{format='hisaab-service-archive-key-dpapi-v1';projectId='dbabgqndqrfsjusljmmo';keyDpapi=ConvertFrom-SecureString $secure}
    $stream=[IO.File]::Open($keyFile,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try {$bytes=[Text.UTF8Encoding]::new($false).GetBytes(($envelope | ConvertTo-Json -Compress));$stream.Write($bytes);$stream.Flush($true)}
    finally {$stream.Dispose()}
  }
  $archiveKey=Read-ProtectedText $keyFile 'hisaab-service-archive-key-dpapi-v1' 'keyDpapi'
  $control=Read-ProtectedText (Join-Path $directory 'hisaab-control-v1.dpapi.json') 'hisaab-control-dpapi-v1' 'encryptedSecrets' | ConvertFrom-Json
  $checkpointKey=Read-ProtectedText (Join-Path $directory 'hisaab-database-checkpoint-key-v1.dpapi.json') 'hisaab-database-checkpoint-key-dpapi-v1' 'keyDpapi'
  if ($control.format -ne 'hisaab-control-keys-v1' -or $control.recoveryId -ne 'dbabgqndqrfsjusljmmo' -or
      $control.registryId -ne '656a2090-8e8a-440e-83a9-cf3127cc5a66' -or
      $control.endpoint -ne 'https://hisaab-control.jamalarain186.workers.dev') { throw 'Wrong control identity.' }
  $keys=@($archiveKey,$control.revocationKey,$control.tokens.operator,$checkpointKey)
  if (@($keys | Where-Object {$_ -notmatch '^[a-f0-9]{64}$'}).Count -or
      @($keys | Select-Object -Unique).Count -ne 4) { throw 'Recovery key validation failed.' }
  $note=[ordered]@{
    format='hisaab-owner-recovery-note-v1';projectId='dbabgqndqrfsjusljmmo'
    controlEndpoint=$control.endpoint;registryId=$control.registryId
    b2AccountId='69a1f9a5824a';b2BucketId='56292af1efb93aa5a822041a'
    b2BucketName='hisaab-dbabgqndqrfsjusljmmo-recovery'
    archiveKey=$archiveKey;revocationKey=$control.revocationKey
    controlOperatorToken=$control.tokens.operator;databaseCheckpointKey=$checkpointKey
  }
  $json=$note | ConvertTo-Json -Compress
  $hash=[Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($json))).ToLowerInvariant()
  if ($Action -eq 'VerifyReceipt') {
    if ((Get-Item -LiteralPath $receiptFile).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Unexpected receipt path.' }
    $saved=Get-Content -LiteralPath $receiptFile -Raw | ConvertFrom-Json
    if ($saved.format -ne 'hisaab-owner-recovery-note-receipt-v1' -or
        $saved.projectId -ne $note.projectId -or $saved.registryId -ne $note.registryId -or
        $saved.noteSha256 -cne $hash -or $saved.status -ne 'owner-note-readback-verified' -or
        $saved.independentSaveOwnerAttested -isnot [bool] -or -not $saved.independentSaveOwnerAttested -or
        [DateTimeOffset]::Parse($saved.verifiedAt) -gt [DateTimeOffset]::UtcNow.AddMinutes(1)) { throw 'Receipt mismatch.' }
    $saved | ConvertTo-Json -Compress
  } elseif ($Action -eq 'Prepare') {
    Write-Host 'Recovery note prepared from existing protected keys. No key is printed or uploaded.'
    Write-Host 'Owner password-manager save/readback remains required. Production capture remains disabled.'
  } else {
    if ($Action -eq 'SaveAndVerify') {
    Write-Host 'Hisaab owner recovery note - private owner console only'
    Write-Host 'Save this note in your existing password manager, accessible independently of this computer.'
    Write-Host 'Do not paste it into chat, screenshots, email, Git, or a shared document.'
    Write-Host 'The note includes archive/journal recovery keys; protect it like a master password.'
    if ((Read-Host 'Type SHOW to reveal locally') -cne 'SHOW') { throw 'Owner cancelled.' }
    [Console]::WriteLine('----- BEGIN PRIVATE RECOVERY NOTE -----')
    [Console]::WriteLine($json)
    [Console]::WriteLine('----- END PRIVATE RECOVERY NOTE -----')
    $null=Read-Host 'Save only the JSON line in your password manager, then press Enter'
    [Console]::Clear()
    }
    Write-Host 'Apni saved password-manager note ka POORA block copy karein: pehle { se aakhri } tak.'
    Write-Host 'Sirf note ka naam, archiveKey, revocationKey ya koi ek key paste na karein.'
    Write-Host 'Paste ke baad ENTER do baar dabayein. Input hidden rahega. Khaali input se cancel hoga.'
    $matched=$false
    for($attempt=1;$attempt -le 3 -and -not $matched;$attempt++) {
      $pasted=''
      for($line=0;$line -lt 100;$line++) {
        $prompt=if($line -eq 0){'POORA saved block (hidden)'}else{'Agli line / finish ke liye khaali Enter'}
        $readback=Read-Host $prompt -AsSecureString
        $held.Add($readback)
        if($readback.Length -eq 0){break}
        $pointer=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($readback);$pointers.Add($pointer)
        $pasted += [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer) + "`n"
        if([Text.Encoding]::UTF8.GetByteCount($pasted) -gt 16384 -or $line -eq 99) {throw 'Readback too large.'}
      }
      if(-not $pasted.Length){throw 'Owner cancelled.'}
      $result=Test-RecoveryNoteText $pasted $note
      $pasted=$null
      if($result -eq 'match') {$matched=$true;break}
      if($result -eq 'different-note') {
        Write-Host 'Yeh saved note current Hisaab recovery note se match nahi hui. Puri original note dobara copy karein.'
      } else {
        Write-Host 'Poora JSON block nahi mila. { se } tak sab copy karein, sirf title ya ek key nahi.'
      }
      Write-Host 'Dobara paste kar sakte hain; khaali Enter se cancel hoga. Koi key badli nahi gayi.'
    }
    if(-not $matched){throw 'Readback not verified.'}
    Write-Host 'Poora saved block match ho gaya.'
    $confirmation=''
    for($confirmAttempt=0;$confirmAttempt -lt 3 -and -not $confirmation.Length;$confirmAttempt++) {
      $confirmation=Read-Host 'Password manager mein save hai? Ab SAVED likhein'
    }
    if ($confirmation -cne 'SAVED') {throw 'Independent save not confirmed.'}
    $receipt=@{format='hisaab-owner-recovery-note-receipt-v1';projectId=$note.projectId;registryId=$note.registryId;
      status='owner-note-readback-verified';verifiedAt=[DateTimeOffset]::UtcNow.ToString('O');
      noteSha256=$hash;independentSaveOwnerAttested=$true;physicalDisasterRestoreTested=$false;secretValuesIncluded=$false}
    if ((Test-Path -LiteralPath $receiptFile) -and
        ((Get-Item -LiteralPath $receiptFile).Attributes -band [IO.FileAttributes]::ReparsePoint)) { throw 'Unexpected receipt path.' }
    $stream=[IO.File]::Open($receiptFile,[IO.FileMode]::OpenOrCreate,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try {$bytes=[Text.UTF8Encoding]::new($false).GetBytes(($receipt | ConvertTo-Json -Compress));$stream.SetLength(0);$stream.Write($bytes);$stream.Flush($true)}
    finally {$stream.Dispose()}
    Write-Host 'Verified saved-note readback. Close this PowerShell window to remove its private scrollback.'
    Write-Host 'No production backup, billing or app-readiness setting was enabled by this step.'
  }
} catch {
  Write-Host 'Recovery note step stopped. Existing keys are preserved; no secret is included in this result.'
  $exitCode=1
} finally {
  foreach($pointer in $pointers) {if ($pointer -ne [IntPtr]::Zero) {[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer)}}
  foreach($secure in $held) {$secure.Dispose()}
  $json=$null;$note=$null;$entered=$null;$pasted=$null;$control=$null;$archiveKey=$null;$checkpointKey=$null;$keys=$null
}
exit $exitCode
