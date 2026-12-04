#requires -Version 7.0
[CmdletBinding()]
param([Parameter(Mandatory = $true)][string]$ReceiptFile, [switch]$Probe, [switch]$Inventory)
$ErrorActionPreference = 'Stop'
$secure = $null; $plain = $null; $inputJson = $null; $credential = $null
$ptr = [IntPtr]::Zero
$child = $null
try {
  if ($Probe -and $Inventory) { throw 'Choose one verification operation.' }
  $directory = [IO.Path]::GetFullPath((Join-Path $env:LOCALAPPDATA 'Hisaab\Operations'))
  $receiptPath = [IO.Path]::GetFullPath($ReceiptFile)
  if ([IO.Path]::GetDirectoryName($receiptPath) -ne $directory -or
    [IO.Path]::GetFileName($receiptPath) -notmatch '^hisaab-archive-(writer|reader)-[a-f0-9]{12}\.receipt\.json$' -or
    ((Get-Item -LiteralPath $directory).Attributes -band [IO.FileAttributes]::ReparsePoint)) {
    throw 'Unexpected protected receipt path.'
  }
  $receipt = Get-Content -LiteralPath $receiptPath -Raw | ConvertFrom-Json
  if ($receipt.status -ne 'created-scope-verified' -or $receipt.role -notin @('reader', 'writer') -or
    $receipt.request.accountId -ne '69a1f9a5824a' -or @($receipt.request.bucketIds).Count -ne 1 -or
    $receipt.request.bucketIds[0] -ne '56292af1efb93aa5a822041a' -or
    $receipt.request.namePrefix -ne 'hisaab/dbabgqndqrfsjusljmmo/' -or
    $receipt.expirationTimestamp -le [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()) {
    throw 'Unverified credential receipt.'
  }
  $credentialPath = Join-Path $directory ([IO.Path]::GetFileName($receiptPath).Replace('.receipt.json', '.dpapi.json'))
  if ((Get-Item -LiteralPath $credentialPath).Attributes -band [IO.FileAttributes]::ReparsePoint) {
    throw 'Unexpected credential path.'
  }
  $credential = Get-Content -LiteralPath $credentialPath -Raw | ConvertFrom-Json
  if ($credential.format -ne 'hisaab-b2-credential-dpapi-v1' -or
    $credential.keyId -ne $receipt.keyId -or $credential.role -ne $receipt.role -or
    $credential.accountId -ne $receipt.request.accountId -or
    $credential.bucketId -ne $receipt.request.bucketIds[0] -or
    $credential.recoveryId -ne 'dbabgqndqrfsjusljmmo' -or
    $credential.namePrefix -ne $receipt.request.namePrefix) { throw 'Credential identity mismatch.' }
  $secure = ConvertTo-SecureString $credential.applicationKeyDpapi
  $ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
  $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)
  $inputJson = @{
    accountId = $credential.accountId; bucketId = $credential.bucketId
    keyId = $credential.keyId; applicationKey = $plain
    recoveryId = $credential.recoveryId; role = $credential.role
    probeIntentPath = if ($Probe) { Join-Path $directory ('b2-probe-' + [guid]::NewGuid().ToString() + '.json') } else { $null }
  } | ConvertTo-Json -Compress
  $start = [Diagnostics.ProcessStartInfo]::new()
  $start.FileName = (Get-Command node).Source
  $start.ArgumentList.Add((Join-Path $PSScriptRoot 'inspect-b2.mjs'))
  if ($Probe) { $start.ArgumentList.Add('--probe') }
  if ($Inventory) { $start.ArgumentList.Add('--inventory') }
  $start.UseShellExecute = $false; $start.CreateNoWindow = $true
  $start.RedirectStandardInput = $true; $start.RedirectStandardOutput = $true; $start.RedirectStandardError = $true
  $null = $start.Environment.Remove('NODE_DEBUG')
  $null = $start.Environment.Remove('NODE_OPTIONS')
  $child = [Diagnostics.Process]::Start($start)
  $outputTask = $child.StandardOutput.ReadToEndAsync()
  $errorTask = $child.StandardError.ReadToEndAsync()
  $child.StandardInput.WriteLine($inputJson)
  $child.StandardInput.Close()
  if (-not $child.WaitForExit(60000)) { $child.Kill($true); throw 'Inspection timed out.' }
  $report = $outputTask.GetAwaiter().GetResult() | ConvertFrom-Json
  if ($child.ExitCode -ne 0) {
    if ($report.status -eq 'failed-b2-inspect' -and
      $report.code -in @('validation', 'request', 'metadata', 'inspection-failed') -and
      $report.phase -in @('read-input', 'parse-input', 'construct-client', 'provider-preflight', 'disposable-probe') -and
      @($report.adapterLines).Count -le 8 -and
      @($report.adapterLines | Where-Object { $_ -isnot [long] -and $_ -isnot [int] -or $_ -lt 1 -or $_ -gt 10000 }).Count -eq 0) {
      $report | Select-Object status,phase,code,adapterLines,checks | ConvertTo-Json -Depth 3
    }
    throw 'Provider preflight failed.'
  }
  $expectedStatus = if ($Probe) { 'verified-disposable-b2-probe' } else { 'verified-private-b2' }
  if ($report.status -ne $expectedStatus -or $report.accountId -ne $receipt.request.accountId -or
    $report.bucketId -ne $receipt.request.bucketIds[0] -or $report.prefix -ne $receipt.request.namePrefix) {
    throw 'Inspection response mismatch.'
  }
  $report | ConvertTo-Json -Depth 6
} catch {
  Write-Host 'B2 verification stopped. Existing probe intents are preserved; no secret was printed.'
  exit 1
} finally {
  if ($ptr -ne [IntPtr]::Zero) { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
  if ($secure) { $secure.Dispose() }
  if ($child) { $child.Dispose() }
  $plain = $null; $inputJson = $null; $credential = $null
}
