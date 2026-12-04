import test from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs/promises";
import os from "node:os";
import path from "node:path";
import { randomUUID } from "node:crypto";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const target = fileURLToPath(
  new URL("../provision-b2-key.ps1", import.meta.url),
);
const windows = { skip: process.platform !== "win32" };
const master = "synthetic-master-private", secret = "synthetic-new-key-private";
const harness = String.raw`
param($Target, $Subdirectory, $Trace, $Mode, $Role)
$ErrorActionPreference = 'Stop'
$script:aclCalls = 0
function Set-Acl {
  param($LiteralPath, $AclObject)
  $script:aclCalls++
  [IO.File]::WriteAllText(($Trace + '.acl'), [string]$script:aclCalls)
  Microsoft.PowerShell.Security\Set-Acl -LiteralPath $LiteralPath -AclObject $AclObject -ErrorAction Stop
}
function Read-Host {
  param($Prompt, [switch]$AsSecureString)
  if (-not $AsSecureString) { throw 'Secret must be read without echo.' }
  if ($Mode -eq 'empty') { return [Security.SecureString]::new() }
  if ($Mode -eq 'keyid') { return ConvertTo-SecureString '69a1f9a5824a' -AsPlainText -Force }
  ConvertTo-SecureString 'synthetic-master-private' -AsPlainText -Force
}
function Invoke-RestMethod {
  param($Method, $MaximumRedirection, $TimeoutSec, [uri]$Uri, $Headers, $ContentType, $Body, [switch]$SkipHeaderValidation)
  if ($MaximumRedirection -ne 0 -or $TimeoutSec -ne 30 -or $Uri.Scheme -ne 'https' -or
    $Uri.Host -notmatch '^(api[0-9]+|api)\.backblazeb2\.com$') { throw 'Unsafe request destination.' }
  Add-Content -LiteralPath $Trace -Value $Uri.AbsolutePath
  switch ($Uri.AbsolutePath) {
    '/b2api/v4/b2_authorize_account' {
      $expected = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes('69a1f9a5824a:synthetic-master-private'))
      if ($Headers.Authorization -ne ('Basic ' + $expected)) { throw 'Bad auth header.' }
      $nativeToken = 'synthetic-session-token:001:abc+/=='
      $headerProbe = [Net.Http.HttpRequestMessage]::new()
      $rejectedByParser = $false
      try { $headerProbe.Headers.Add('Authorization', $nativeToken) }
      catch { $rejectedByParser = $_.Exception.GetBaseException() -is [FormatException] }
      finally { $headerProbe.Dispose() }
      if (-not $rejectedByParser) { throw 'Native token parser regression was not exercised.' }
      if ($Mode -eq 'token-control') { $nativeToken = 'synthetic-token' + [char]13 + [char]10 + 'Injected: unsafe' }
      return @{ accountId = '69a1f9a5824a'; authorizationToken = $nativeToken; apiInfo = @{
        storageApi = @{ apiUrl = 'https://api001.backblazeb2.com'; allowed = @{ capabilities = @('writeKeys') } }
      } }
    }
    '/b2api/v4/b2_list_buckets' {
      if (-not $SkipHeaderValidation -or $Headers.Authorization -ne 'synthetic-session-token:001:abc+/==') {
        throw [FormatException]::new('Synthetic opaque B2 token requires provider header syntax.')
      }
      $bucket = @{ accountId = '69a1f9a5824a'; bucketId = '56292af1efb93aa5a822041a';
        bucketName = 'hisaab-dbabgqndqrfsjusljmmo-recovery'; bucketType = 'allPrivate' }
      if ($Mode -eq 'bucket-count') { return @{ buckets = @() } }
      if ($Mode -eq 'bucket-id') { $bucket.bucketId = 'other' }
      if ($Mode -eq 'bucket-name') { $bucket.bucketName = 'other' }
      if ($Mode -eq 'bucket-account') { $bucket.Remove('accountId') }
      if ($Mode -eq 'bucket-type') { $bucket.bucketType = 'allPublic' }
      return @{ buckets = @($bucket) }
    }
    '/b2api/v4/b2_create_key' {
      if (-not $SkipHeaderValidation -or $Headers.Authorization -ne 'synthetic-session-token:001:abc+/==') {
        throw [FormatException]::new('Synthetic opaque B2 token requires provider header syntax.')
      }
      $request = $Body | ConvertFrom-Json
      if ($Mode -eq 'lost') { throw 'Lost acknowledgement: synthetic-master-private synthetic-new-key-private' }
      $caps = @($request.capabilities)
      if ($Mode -eq 'scope') { $caps += 'writeBuckets' }
      return @{ applicationKeyId = 'new-key-id'; applicationKey = 'synthetic-new-key-private';
        accountId = $request.accountId; bucketIds = $request.bucketIds; namePrefix = $request.namePrefix;
        capabilities = $caps; keyName = $request.keyName;
        expirationTimestamp = [DateTimeOffset]::UtcNow.AddSeconds($request.validDurationInSeconds).ToUnixTimeMilliseconds() }
    }
    default { throw 'Unexpected provider mutation.' }
  }
}
& $Target -Role $Role -CredentialSubdirectory $Subdirectory
if ($LASTEXITCODE) { exit $LASTEXITCODE }
if ($Mode -eq 'repeat') {
  & $Target -Role $Role -CredentialSubdirectory $Subdirectory
  if ($LASTEXITCODE) { exit $LASTEXITCODE }
}
`;

async function run(mode = "success", role = "writer", whatIf = false) {
  const temp = await fs.mkdtemp(
    path.join(os.tmpdir(), "hisaab-b2-provision-test-"),
  );
  const subdirectory = "test-" + randomUUID();
  const operations = path.resolve(
    process.env.LOCALAPPDATA,
    "Hisaab",
    "Operations",
  );
  const destination = path.resolve(operations, subdirectory);
  const script = path.join(temp, "harness.ps1"),
    trace = path.join(temp, "calls.txt");
  try {
    await fs.writeFile(script, harness);
    const result = spawnSync("pwsh.exe", [
      "-NoProfile",
      "-NonInteractive",
      "-File",
      ...(whatIf
        ? [target, "-WhatIf"]
        : [script, target, subdirectory, trace, mode, role]),
    ], { encoding: "utf8", timeout: 30000 });
    assert.ifError(result.error);
    assert.ok(
      !result.stdout.includes(master) && !result.stdout.includes(secret),
    );
    assert.ok(
      !result.stderr.includes(master) && !result.stderr.includes(secret),
    );
    assert.ok(
      !result.stdout.includes("synthetic-session-token") &&
        !result.stderr.includes("synthetic-session-token"),
    );
    const names = await fs.readdir(destination).catch(() => []);
    const statusName = names.find((name) => name.endsWith(".status.json"));
    const setupStatusText = statusName
      ? await fs.readFile(path.join(destination, statusName), "utf8")
      : null;
    if (setupStatusText) {
      assert.ok(
        !setupStatusText.includes(master) && !setupStatusText.includes(secret),
      );
    }
    const setupStatus = setupStatusText ? JSON.parse(setupStatusText) : null;
    const receiptName = names.find((name) => name.endsWith(".receipt.json"));
    const privateName = names.find((name) => name.endsWith(".dpapi.json"));
    const receipt = receiptName
      ? JSON.parse(
        await fs.readFile(path.join(destination, receiptName), "utf8"),
      )
      : null;
    const protectedText = privateName
      ? await fs.readFile(path.join(destination, privateName), "utf8")
      : null;
    if (protectedText) {
      assert.ok(
        !protectedText.includes(master) && !protectedText.includes(secret),
      );
      assert.ok(JSON.parse(protectedText).applicationKeyDpapi.length > 64);
      // Windows DPAPI is exercised for real, not mocked. Verify it can be opened
      // by this same user without ever printing the credential.
      const verifyScript = path.join(temp, "verify.ps1");
      await fs.writeFile(
        verifyScript,
        String.raw`
param($File)
$data = Get-Content -LiteralPath $File -Raw | ConvertFrom-Json
$secure = ConvertTo-SecureString $data.applicationKeyDpapi
$ptr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try {
  if ([Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) -ne 'synthetic-new-key-private') { exit 1 }
} finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr); $secure.Dispose() }
`,
      );
      const verified = spawnSync("pwsh.exe", [
        "-NoProfile",
        "-NonInteractive",
        "-File",
        verifyScript,
        path.join(destination, privateName),
      ], { encoding: "utf8", timeout: 10000 });
      assert.equal(
        verified.status,
        0,
        "DPAPI round trip must succeed without credential output",
      );
      assert.equal(verified.stdout, "");
    }
    return {
      ...result,
      receipt,
      setupStatus,
      receiptCount: names.filter((name) =>
        name.endsWith(".receipt.json")
      ).length,
      aclCalls: Number(
        await fs.readFile(trace + ".acl", "utf8").catch(() => "0"),
      ),
      privateName,
      calls: (await fs.readFile(trace, "utf8").catch(() => "")).trim().split(
        /\r?\n/,
      ).filter(Boolean),
    };
  } finally {
    // Exact generated test directory only, resolved beneath the intended local
    // operations directory. Never remove the parent or owner credentials.
    assert.equal(path.dirname(destination), operations);
    assert.ok(path.basename(destination).startsWith("test-"));
    await fs.rm(destination, { recursive: true, force: true });
    assert.equal(path.dirname(temp), path.resolve(os.tmpdir()));
    assert.ok(path.basename(temp).startsWith("hisaab-b2-provision-test-"));
    await fs.rm(temp, { recursive: true, force: true });
  }
}

test(
  "B2 owner setup WhatIf never prompts, authenticates, creates keys or writes a credential",
  windows,
  async () => {
    const result = await run("success", "writer", true);
    assert.equal(result.status, 0);
    assert.equal(result.receipt, null);
    assert.deepEqual(result.calls, []);
    assert.ok(result.stdout.includes('"bucketIds"'));
  },
);

test(
  "B2 owner setup creates only scoped 90-day role credentials and protects returned secrets using real DPAPI",
  windows,
  async () => {
    for (const role of ["writer", "reader"]) {
      const result = await run("success", role);
      assert.equal(result.status, 0, result.stdout + result.stderr);
      assert.equal(result.receipt.status, "created-scope-verified");
      assert.equal(result.setupStatus.status, "created-scope-verified");
      assert.deepEqual(result.receipt.request.bucketIds, [
        "56292af1efb93aa5a822041a",
      ]);
      assert.equal(
        result.receipt.request.namePrefix,
        "hisaab/dbabgqndqrfsjusljmmo/",
      );
      assert.equal(result.receipt.request.validDurationInSeconds, 7776000);
      const capabilities = result.receipt.request.capabilities;
      assert.equal(capabilities.includes("writeFiles"), role === "writer");
      assert.equal(capabilities.includes("deleteFiles"), role === "writer");
      assert.ok(
        !capabilities.some((c) =>
          /Keys|^writeBucket|bypass|shareFiles/.test(c)
        ),
      );
      assert.deepEqual(result.calls, [
        "/b2api/v4/b2_authorize_account",
        "/b2api/v4/b2_list_buckets",
        "/b2api/v4/b2_create_key",
      ]);
    }
  },
);

test(
  "B2 owner setup reuses a verified owner-only folder without rewriting its ACL",
  windows,
  async () => {
    const result = await run("repeat");
    assert.equal(result.status, 0, result.stdout + result.stderr);
    assert.equal(result.receiptCount, 2);
    assert.equal(result.aclCalls, 1);
    assert.equal(
      result.calls.filter((c) => c.endsWith("create_key")).length,
      2,
    );
  },
);

test(
  "B2 owner setup reports empty input or a public key ID without making any provider request",
  windows,
  async () => {
    for (
      const [mode, code] of [["empty", "missing-secret"], [
        "keyid",
        "key-id-entered",
      ]]
    ) {
      const result = await run(mode);
      assert.equal(result.status, 1);
      assert.deepEqual(result.calls, []);
      assert.equal(result.receipt, null);
      assert.equal(result.setupStatus.status, "failed");
      assert.equal(result.setupStatus.step, "read owner application key");
      assert.equal(result.setupStatus.failureCode, code);
    }
  },
);

test(
  "B2 owner setup rejects control characters in native authorization before another request",
  windows,
  async () => {
    const result = await run("token-control");
    assert.equal(result.status, 1);
    assert.equal(result.receipt, null);
    assert.equal(result.setupStatus.failureCode, "invalid-native-token");
    assert.deepEqual(result.calls, ["/b2api/v4/b2_authorize_account"]);
  },
);

test(
  "B2 owner setup identifies bucket count/identity/privacy failures before creating any key",
  windows,
  async () => {
    for (
      const [mode, code] of [
        ["bucket-count", "bucket-count-mismatch"],
        ["bucket-id", "bucket-id-mismatch"],
        ["bucket-name", "bucket-name-mismatch"],
        ["bucket-account", "bucket-account-mismatch"],
        ["bucket-type", "bucket-not-private"],
      ]
    ) {
      const result = await run(mode);
      assert.equal(result.status, 1);
      assert.equal(result.receipt, null);
      assert.equal(result.setupStatus.failureCode, code);
      assert.equal(
        result.setupStatus.exceptionType,
        "System.Management.Automation.RuntimeException",
      );
      assert.deepEqual(result.calls, [
        "/b2api/v4/b2_authorize_account",
        "/b2api/v4/b2_list_buckets",
      ]);
    }
  },
);

test(
  "B2 owner setup quarantines an unexpected returned capability instead of deploying it",
  windows,
  async () => {
    const result = await run("scope");
    assert.equal(result.status, 1);
    assert.equal(result.receipt.status, "quarantined-scope-mismatch");
    assert.ok(result.privateName);
    assert.equal(
      result.calls.filter((c) => c.endsWith("create_key")).length,
      1,
    );
  },
);

test(
  "B2 owner setup records lost creation acknowledgement and does not retry or disclose provider error secrets",
  windows,
  async () => {
    const result = await run("lost");
    assert.equal(result.status, 1);
    assert.equal(result.receipt.status, "pending");
    assert.equal(result.privateName, undefined);
    assert.equal(
      result.calls.filter((c) => c.endsWith("create_key")).length,
      1,
    );
  },
);
