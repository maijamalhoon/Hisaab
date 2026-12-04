param($Target)
$ErrorActionPreference='Stop'
. (Join-Path (Split-Path -Parent $Target) 'health-smtp-credentials.ps1')
$directory=Join-Path $env:LOCALAPPDATA 'Hisaab\Operations'
$null=New-Item -ItemType Directory -Path $directory -Force
$sid=[Security.Principal.WindowsIdentity]::GetCurrent().User
$acl=Get-Acl -LiteralPath $directory;$acl.SetAccessRuleProtection($true,$false)
foreach($rule in @($acl.GetAccessRules($true,$false,[Security.Principal.SecurityIdentifier]))){$null=$acl.RemoveAccessRuleSpecific($rule)}
$acl.SetOwner($sid);$acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new($sid,'FullControl','ContainerInherit, ObjectInherit','None','Allow'));Set-Acl -LiteralPath $directory -AclObject $acl
$config=@{projectId='dbabgqndqrfsjusljmmo';smtpUser='synthetic@smtp-brevo.com';from='sender@example.test';to='owner@example.test'}
$wrongKey=ConvertTo-SecureString 'synthetic-wrong-provider-key' -AsPlainText -Force
try {$rejected=$false;try{Write-HealthSmtpCredential $config $wrongKey}catch{$rejected=$true};if(-not $rejected){throw 'Wrong provider key accepted'}}finally{$wrongKey.Dispose()}
if(Test-Path -LiteralPath (Join-Path $directory 'hisaab-health-smtp-v1.dpapi.json')){throw 'Rejected input created a credential'}
$keyText='xsmtpsib-synthetic-fixture-never-use-with-a-provider'
$key=ConvertTo-SecureString $keyText -AsPlainText -Force
try {Write-HealthSmtpCredential $config $key}finally{$key.Dispose()}
$saved=Read-PrivateHealthSmtpCredential
if($saved.smtpKey -cne $keyText -or -not $saved.requireTls -or $saved.smtpPort -ne 465){throw 'Private roundtrip failed'}
$file=Join-Path $directory 'hisaab-health-smtp-v1.dpapi.json';$before=(Get-FileHash -LiteralPath $file).Hash
$key=ConvertTo-SecureString $keyText -AsPlainText -Force
try {$rejected=$false;try{Write-HealthSmtpCredential $config $key}catch{$rejected=$true};if(-not $rejected){throw 'Existing credential replaced'}}finally{$key.Dispose()}
if((Get-FileHash -LiteralPath $file).Hash -ne $before){throw 'Existing envelope changed'}
$invalid=@{projectId=$config.projectId;smtpUser=$config.smtpUser;from="bad`r`nBcc:other@example.test";to=$config.to}
$rejected=$false;try{Assert-HealthSmtpConfiguration $invalid}catch{$rejected=$true};if(-not $rejected){throw 'Header injection accepted'}
$configurationFile=Join-Path $directory 'defaults.json';$config | ConvertTo-Json | Set-Content -LiteralPath $configurationFile
$redirected=& (Get-Command pwsh).Source -NoProfile -NonInteractive -File $Target -Action Capture -DefaultsFile $configurationFile
if($LASTEXITCODE -ne 1 -or ($redirected -join '').Contains($keyText)){throw 'Redirected capture was not rejected safely'}
Set-Content -LiteralPath $file -Value '{"format":"hisaab-health-smtp-dpapi-v1","projectId":"dbabgqndqrfsjusljmmo","encryptedSecrets":"corrupt"}'
$corrupt=(Get-FileHash -LiteralPath $file).Hash
$rejected=$false;try{$null=Read-PrivateHealthSmtpCredential}catch{$rejected=$true};if(-not $rejected){throw 'Corrupt envelope accepted'}
if((Get-FileHash -LiteralPath $file).Hash -ne $corrupt){throw 'Corrupt credential replaced'}
Write-Output 'PASS protected SMTP capture/privacy/identity/TLS and preservation checks'
