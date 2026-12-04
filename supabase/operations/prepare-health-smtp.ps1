#requires -Version 7.0
[CmdletBinding()]
param([ValidateSet('Capture','Inspect')][string]$Action='Capture',[string]$DefaultsFile)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'health-smtp-credentials.ps1')
$key=$null;$payload=$null
try {
  if ($Action -eq 'Capture') {
    if ([Console]::IsInputRedirected -or [Console]::IsOutputRedirected -or [Console]::IsErrorRedirected -or $Host.Name -ne 'ConsoleHost') {throw 'Owner interactive console required.'}
    if(-not $DefaultsFile -or ((Get-Item -LiteralPath $DefaultsFile).Attributes -band [IO.FileAttributes]::ReparsePoint)) {throw 'Explicit operational mailbox settings required.'}
    $configuration=Get-Content -LiteralPath $DefaultsFile -Raw | ConvertFrom-Json
    Assert-HealthSmtpConfiguration $configuration
    $null=Get-HealthSmtpDirectory
    Write-Host 'Brevo SMTP tab se Hisaab health alerts ki nayi SMTP key copy karein.'
    Write-Host 'Sirf SMTP key paste karein. API key, B2 key, database password ya recovery note nahi.'
    Write-Host 'Input hidden rahega. Key chat/screenshot mein na bhejein.'
    $key=Read-Host 'Brevo SMTP key (hidden)' -AsSecureString
    Write-HealthSmtpCredential $configuration $key
  }
  $payload=Read-PrivateHealthSmtpCredential
  [ordered]@{status='protected-health-smtp-ready';projectId=$payload.projectId;
    host=$payload.smtpHost;port=$payload.smtpPort;tlsRequired=$payload.requireTls;
    secretValuesIncluded=$false;monitorActivationRequested=$false;testEmailSentByThisStep=$false} | ConvertTo-Json -Compress
} catch {Write-Host 'SMTP setup stopped. Existing keys are preserved; no secret is printed.';exit 1}
finally {if($key){$key.Dispose()};$payload=$null;$configuration=$null}
