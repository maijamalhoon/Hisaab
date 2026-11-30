// Feasibility experiment only. Software keys stand in for device-bound native keys.
// This does not test Keystore, Keychain, biometrics, database encryption, or auth.
import assert from 'node:assert/strict';
import { randomBytes, createCipheriv, createDecipheriv, scryptSync, hkdfSync, timingSafeEqual } from 'node:crypto';
import { writeFileSync, readFileSync, renameSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = dirname(fileURLToPath(import.meta.url));
const results = [];
const context = { schema: 1, account: 'synthetic-account-A', vault: 'synthetic-vault-A' };
const aad = (ctx, purpose) => Buffer.from(JSON.stringify({ ...ctx, purpose }));
const encode = value => Buffer.from(JSON.stringify(value));
const decode = bytes => JSON.parse(bytes.toString('utf8'));

function seal(key, plain, associatedData) {
  const nonce = randomBytes(12);
  const cipher = createCipheriv('aes-256-gcm', key, nonce);
  cipher.setAAD(associatedData);
  return { v: 1, nonce: nonce.toString('base64'), body: Buffer.concat([cipher.update(plain), cipher.final()]).toString('base64'), tag: cipher.getAuthTag().toString('base64') };
}
function open(key, envelope, associatedData) {
  assert.equal(envelope.v, 1);
  const decipher = createDecipheriv('aes-256-gcm', key, Buffer.from(envelope.nonce, 'base64'));
  decipher.setAAD(associatedData);
  decipher.setAuthTag(Buffer.from(envelope.tag, 'base64'));
  return Buffer.concat([decipher.update(Buffer.from(envelope.body, 'base64')), decipher.final()]);
}
function pinKey(pin, salt) {
  assert.match(pin, /^(?:\d{4}|\d{6})$/);
  // Test parameter only, not a selected/tuned production KDF policy.
  return scryptSync(pin, salt, 32, { N: 16384, r: 8, p: 1, maxmem: 64 * 1024 * 1024 });
}
function wrapPin(dbKey, deviceKey, pin, ctx = context) {
  const salt = randomBytes(32);
  const derived = pinKey(pin, salt);
  try {
    const inner = seal(derived, dbKey, aad(ctx, 'pin-unlock'));
    const outer = seal(deviceKey, encode({ salt: salt.toString('base64'), inner }), aad(ctx, 'device-pin-envelope'));
    return outer;
  } finally { derived.fill(0); }
}
function unlockPin(outer, deviceKey, pin, ctx = context) {
  const { salt, inner } = decode(open(deviceKey, outer, aad(ctx, 'device-pin-envelope')));
  const derived = pinKey(pin, Buffer.from(salt, 'base64'));
  try { return open(derived, inner, aad(ctx, 'pin-unlock')); }
  finally { derived.fill(0); }
}
function alter(envelope, field) {
  const copy = structuredClone(envelope);
  const bytes = Buffer.from(copy[field], 'base64');
  bytes[0] ^= 1;
  copy[field] = bytes.toString('base64');
  return copy;
}
function test(name, fn) {
  fn();
  results.push({ name, passed: true });
}

const dbKey = randomBytes(32);
const deviceKey = randomBytes(32);
const fourDigit = wrapPin(dbKey, deviceKey, '4826');
const sixDigit = wrapPin(dbKey, deviceKey, '482613');

test('four-digit unlock recovers random database key', () => assert(timingSafeEqual(unlockPin(fourDigit, deviceKey, '4826'), dbKey)));
test('six-digit unlock recovers same independent database key', () => assert(timingSafeEqual(unlockPin(sixDigit, deviceKey, '482613'), dbKey)));
test('wrong PIN fails authentication', () => assert.throws(() => unlockPin(fourDigit, deviceKey, '4827')));
test('short and malformed PINs rejected', () => { assert.throws(() => wrapPin(dbKey, deviceKey, '123')); assert.throws(() => wrapPin(dbKey, deviceKey, '12ab')); });
test('copied envelope cannot unlock under another device key', () => assert.throws(() => unlockPin(fourDigit, randomBytes(32), '4826')));
test('account substitution fails authenticated context', () => assert.throws(() => unlockPin(fourDigit, deviceKey, '4826', { ...context, account: 'synthetic-account-B' })));
test('vault substitution fails authenticated context', () => assert.throws(() => unlockPin(fourDigit, deviceKey, '4826', { ...context, vault: 'synthetic-vault-B' })));
for (const field of ['body', 'tag', 'nonce']) test(`outer ${field} tampering rejected`, () => assert.throws(() => unlockPin(alter(fourDigit, field), deviceKey, '4826')));
test('inner ciphertext tampering rejected even after valid outer wrapping', () => {
  const inner = decode(open(deviceKey, fourDigit, aad(context, 'device-pin-envelope')));
  inner.inner = alter(inner.inner, 'body');
  const rewritten = seal(deviceKey, encode(inner), aad(context, 'device-pin-envelope'));
  assert.throws(() => unlockPin(rewritten, deviceKey, '4826'));
});
test('new PIN wrapper does not change database key', () => {
  const unwrapped = unlockPin(fourDigit, deviceKey, '4826');
  const changed = wrapPin(unwrapped, deviceKey, '246824');
  assert(timingSafeEqual(unlockPin(changed, deviceKey, '246824'), dbKey));
  assert.throws(() => unlockPin(changed, deviceKey, '4826'));
  unwrapped.fill(0);
});
test('same key wraps to randomized envelopes', () => assert.notEqual(JSON.stringify(fourDigit), JSON.stringify(wrapPin(dbKey, deviceKey, '4826'))));
test('envelope JSON contains neither raw database key nor PIN', () => {
  const json = JSON.stringify(fourDigit);
  assert(!json.includes(dbKey.toString('base64')));
  assert(!json.includes('4826'));
});

// Model the separate biometric-key path, not user presence or a native API.
const biometricKey = randomBytes(32);
const bioEnvelope = seal(biometricKey, dbKey, aad(context, 'biometric-unlock'));
test('independent biometric-key envelope recovers same key', () => assert(timingSafeEqual(open(biometricKey, bioEnvelope, aad(context, 'biometric-unlock')), dbKey)));
test('PIN wrapper cannot act as biometric wrapper', () => assert.throws(() => open(deviceKey, bioEnvelope, aad(context, 'device-pin-envelope'))));
test('invalidated biometric key does not corrupt valid PIN route', () => {
  assert.throws(() => open(randomBytes(32), bioEnvelope, aad(context, 'biometric-unlock')));
  assert(timingSafeEqual(unlockPin(fourDigit, deviceKey, '4826'), dbKey));
});

// An explicit backup has its own high-entropy recovery material, not the app PIN.
const recoverySecret = randomBytes(32);
const backupSalt = randomBytes(32);
const backupKey = Buffer.from(hkdfSync('sha256', recoverySecret, backupSalt, 'hisaab-backup-v1', 32));
const syntheticPending = encode({ account: context.account, movements: [{ id: 'synthetic-pending-1', minor: '120000', state: 'local-only' }] });
const backup = seal(backupKey, syntheticPending, aad(context, 'portable-backup'));
test('separate backup key round-trip preserves pending record', () => assert.deepEqual(decode(open(backupKey, backup, aad(context, 'portable-backup'))), decode(syntheticPending)));
test('database key cannot decrypt portable backup', () => assert.throws(() => open(dbKey, backup, aad(context, 'portable-backup'))));
test('backup tampering rejected', () => assert.throws(() => open(backupKey, alter(backup, 'body'), aad(context, 'portable-backup'))));

// File experiment: simulate wrapper replacement with interruption before commit.
// Only encrypted synthetic envelopes and status labels are written; no raw keys.
const manifestPath = join(root, 'synthetic-envelope-state.json');
const stagedPath = join(root, 'synthetic-envelope-state.staged.json');
const state = { schema: 1, account: context.account, vault: context.vault, wrapper: fourDigit, pending: 1, signedIn: true };
writeFileSync(manifestPath, JSON.stringify(state));
test('interrupted PIN change leaves old committed wrapper usable', () => {
  const staged = { ...state, wrapper: wrapPin(dbKey, deviceKey, '135791') };
  writeFileSync(stagedPath, JSON.stringify(staged));
  assert(timingSafeEqual(unlockPin(JSON.parse(readFileSync(manifestPath, 'utf8')).wrapper, deviceKey, '4826'), dbKey));
});
test('verified wrapper replacement preserves vault and pending count', () => {
  const staged = JSON.parse(readFileSync(stagedPath, 'utf8'));
  assert(timingSafeEqual(unlockPin(staged.wrapper, deviceKey, '135791'), dbKey));
  renameSync(stagedPath, manifestPath);
  const committed = JSON.parse(readFileSync(manifestPath, 'utf8'));
  assert.equal(committed.vault, context.vault);
  assert.equal(committed.pending, 1);
  assert.throws(() => unlockPin(committed.wrapper, deviceKey, '4826'));
});
test('sign-out model seals pending vault instead of deleting it', () => {
  const committed = JSON.parse(readFileSync(manifestPath, 'utf8'));
  const signedOut = { ...committed, signedIn: false, mountingAllowed: false };
  writeFileSync(manifestPath, JSON.stringify(signedOut));
  const retained = JSON.parse(readFileSync(manifestPath, 'utf8'));
  assert.equal(retained.pending, 1);
  assert.equal(retained.mountingAllowed, false);
  assert(timingSafeEqual(unlockPin(retained.wrapper, deviceKey, '135791'), dbKey));
});

const report = {
  runtime: process.version,
  implementation: 'Node built-in crypto (OpenSSL), AES-256-GCM, scrypt, HKDF-SHA256',
  result: `${results.length}/${results.length} checks passed`,
  checks: results,
  boundary: [
    'Synthetic account/record only; no application or user secrets used.',
    'Software device/biometric keys are not non-exportable and do not simulate hardware security.',
    'No native authentication, retry-throttle, database, process-crash, fsync/power-loss or cross-device recovery guarantee tested.',
    'scrypt parameters are test-only, not a production mobile calibration.',
    'Short PIN has low entropy; this model does not prove resistance to rooted-device or compromised-process attack.',
    'JavaScript zeroing reduces selected buffer lifetime but does not prove complete memory erasure.'
  ]
};
writeFileSync(join(root, 'results.json'), JSON.stringify(report, null, 2) + '\n');
for (const key of [dbKey, deviceKey, biometricKey, recoverySecret, backupKey]) key.fill(0);
console.log(JSON.stringify({ runtime: report.runtime, result: report.result, tested: 'software envelope separation/tamper checks only', report: join(root, 'results.json') }, null, 2));
