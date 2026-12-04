function Get-HealthSmtpDirectory {
  $directory=Join-Path $env:LOCALAPPDATA 'Hisaab\Operations'
  if (-not (Test-Path -LiteralPath $directory) -or
      ((Get-Item -LiteralPath $directory).Attributes -band [IO.FileAttributes]::ReparsePoint)) {throw 'Protected operations directory required.'}
  $sid=[Security.Principal.WindowsIdentity]::GetCurrent().User
  $acl=Get-Acl -LiteralPath $directory
  if (-not $acl.AreAccessRulesProtected -or $acl.GetOwner([Security.Principal.SecurityIdentifier]).Value -ne $sid.Value) {throw 'Owner-only operations directory required.'}
  foreach($rule in $acl.GetAccessRules($true,$true,[Security.Principal.SecurityIdentifier])) {
    if($rule.IdentityReference.Value -ne $sid.Value -or $rule.AccessControlType -ne 'Allow') {throw 'Unexpected operations access.'}
  }
  return $directory
}

function Assert-HealthSmtpConfiguration($Configuration) {
  if ($Configuration.projectId -ne 'dbabgqndqrfsjusljmmo') {throw 'Wrong SMTP project.'}
  foreach($field in @('smtpUser','from','to')) {
    $email=[string]$Configuration.$field
    if ($email.Length -gt 254 -or $email -cnotmatch '^[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$') {throw 'Invalid operational mailbox.'}
  }
  if (-not $Configuration.smtpUser.EndsWith('@smtp-brevo.com',[StringComparison]::OrdinalIgnoreCase)) {throw 'Expected observed Brevo SMTP login.'}
}

function Write-HealthSmtpCredential($Configuration,[Security.SecureString]$Key) {
  $directory=Get-HealthSmtpDirectory
  Assert-HealthSmtpConfiguration $Configuration
  $file=Join-Path $directory 'hisaab-health-smtp-v1.dpapi.json'
  if (Test-Path -LiteralPath $file) {throw 'Existing SMTP credential is preserved; rotation requires an explicit operation.'}
  $ptr=[IntPtr]::Zero;$serialized=$null;$plainKey=$null;$protected=$null
  try {
    $ptr=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($Key)
    $plainKey=[Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
    if ($plainKey -cnotmatch '^xsmtpsib-[!-~]{20,1024}$') {throw 'Expected a Brevo SMTP key, not an API/B2/database key.'}
    $payload=[ordered]@{format='hisaab-health-smtp-v1';projectId=$Configuration.projectId;
      smtpHost='smtp-relay.brevo.com';smtpPort=465;requireTls=$true;
      smtpUser=$Configuration.smtpUser;from=$Configuration.from;to=$Configuration.to;
      smtpKey=$plainKey;createdAt=[DateTimeOffset]::UtcNow.ToString('O')}
    $serialized=$payload | ConvertTo-Json -Compress
    $protected=ConvertTo-SecureString $serialized -AsPlainText -Force
    $envelope=@{format='hisaab-health-smtp-dpapi-v1';projectId=$Configuration.projectId;encryptedSecrets=ConvertFrom-SecureString $protected}
    $stream=[IO.File]::Open($file,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
    try {$bytes=[Text.UTF8Encoding]::new($false).GetBytes(($envelope | ConvertTo-Json -Compress));$stream.Write($bytes);$stream.Flush($true)}finally{$stream.Dispose()}
  } finally {
    if($ptr -ne [IntPtr]::Zero){[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)}
    if($protected){$protected.Dispose()};$plainKey=$null;$serialized=$null;$payload=$null
  }
}

# Private consumers must keep this return value in memory and send secrets only
# through private stdin/environment, never format it into an operator result.
function Read-PrivateHealthSmtpCredential {
  $file=Join-Path (Get-HealthSmtpDirectory) 'hisaab-health-smtp-v1.dpapi.json'
  $item=Get-Item -LiteralPath $file
  if (($item.Attributes -band [IO.FileAttributes]::ReparsePoint) -or $item.Length -gt 65536) {throw 'Unexpected SMTP credential path.'}
  $envelope=Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
  if($envelope.format -ne 'hisaab-health-smtp-dpapi-v1' -or $envelope.projectId -ne 'dbabgqndqrfsjusljmmo') {throw 'Wrong protected SMTP identity.'}
  $secure=ConvertTo-SecureString $envelope.encryptedSecrets;$ptr=[IntPtr]::Zero
  try {
    $ptr=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    $payload=[Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) | ConvertFrom-Json
    Assert-HealthSmtpConfiguration $payload
    if($payload.format -ne 'hisaab-health-smtp-v1' -or $payload.smtpHost -ne 'smtp-relay.brevo.com' -or
       $payload.smtpPort -ne 465 -or $payload.requireTls -isnot [bool] -or -not $payload.requireTls -or
       $payload.smtpKey -cnotmatch '^xsmtpsib-[!-~]{20,1024}$') {throw 'Invalid protected SMTP configuration.'}
    return $payload
  } finally {if($ptr -ne [IntPtr]::Zero){[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)};$secure.Dispose()}
}
