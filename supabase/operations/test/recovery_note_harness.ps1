param([string]$Directory)
$ErrorActionPreference='Stop'
$null=New-Item -ItemType Directory -Path $Directory -Force
$sid=[Security.Principal.WindowsIdentity]::GetCurrent().User
$acl=Get-Acl -LiteralPath $Directory
$acl.SetAccessRuleProtection($true,$false)
foreach($rule in @($acl.GetAccessRules($true,$false,[Security.Principal.SecurityIdentifier]))) {$null=$acl.RemoveAccessRuleSpecific($rule)}
$acl.SetOwner($sid)
$acl.AddAccessRule([Security.AccessControl.FileSystemAccessRule]::new($sid,'FullControl','ContainerInherit, ObjectInherit','None','Allow'))
Set-Acl -LiteralPath $Directory -AclObject $acl
$control=@{format='hisaab-control-keys-v1';recoveryId='dbabgqndqrfsjusljmmo';registryId='656a2090-8e8a-440e-83a9-cf3127cc5a66';
  endpoint='https://hisaab-control.jamalarain186.workers.dev';revocationKey=('a'*64);tokens=@{operator=('b'*64)}} | ConvertTo-Json -Depth 3 -Compress
$secure=ConvertTo-SecureString $control -AsPlainText -Force
try {@{format='hisaab-control-dpapi-v1';encryptedSecrets=ConvertFrom-SecureString $secure} | ConvertTo-Json -Compress |
  Set-Content -LiteralPath (Join-Path $Directory 'hisaab-control-v1.dpapi.json')}
finally {$secure.Dispose()}
$secure=ConvertTo-SecureString ('c'*64) -AsPlainText -Force
try {@{format='hisaab-database-checkpoint-key-dpapi-v1';projectId='dbabgqndqrfsjusljmmo';keyDpapi=ConvertFrom-SecureString $secure} |
  ConvertTo-Json -Compress | Set-Content -LiteralPath (Join-Path $Directory 'hisaab-database-checkpoint-key-v1.dpapi.json')}
finally {$secure.Dispose()}
