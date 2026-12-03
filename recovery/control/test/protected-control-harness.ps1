param($Target)
$ErrorActionPreference = 'Stop'
$directory = Join-Path $env:LOCALAPPDATA 'Hisaab\Operations'
$null = New-Item -ItemType Directory -Path $directory -Force
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User
$acl = Get-Acl -LiteralPath $directory
$acl.SetAccessRuleProtection($true, $false)
foreach ($rule in @($acl.GetAccessRules($true,$false,[Security.Principal.SecurityIdentifier]))) {
  $null = $acl.RemoveAccessRuleSpecific($rule)
}
$acl.SetOwner($sid)
$acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new($sid,'FullControl','ContainerInherit, ObjectInherit','None','Allow'))
Set-Acl -LiteralPath $directory -AclObject $acl
& $Target -Action prepare | Out-Null
$file = Join-Path $directory 'hisaab-control-v1.dpapi.json'
$hash = (Get-FileHash -LiteralPath $file).Hash
& $Target -Action prepare | Out-Null
if ((Get-FileHash -LiteralPath $file).Hash -ne $hash) { throw 'Keys were regenerated.' }
$envelope = Get-Content -LiteralPath $file -Raw | ConvertFrom-Json
$secure = ConvertTo-SecureString $envelope.encryptedSecrets
$ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try {
  $payload = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) | ConvertFrom-Json
  $keys = @($payload.tokens.edge,$payload.tokens.archive,$payload.tokens.monitor,$payload.tokens.operator,$payload.revocationKey)
  if (@($keys | Select-Object -Unique).Count -ne 5 -or @($keys | Where-Object {$_ -notmatch '^[a-f0-9]{64}$'}).Count) { throw 'Invalid keys.' }
} finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr); $secure.Dispose() }
Set-Content -LiteralPath $file -Value '{"format":"hisaab-control-dpapi-v1","encryptedSecrets":"corrupt"}'
