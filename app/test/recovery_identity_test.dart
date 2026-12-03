import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/auth/account_access.dart';

import 'support/recovery_fixtures.dart';

void main() {
  test(
    'only a new OTP plus live owner check issues a vault-bound permit',
    () async {
      final f = RecoveryAuthFixture();
      await f.initialize();
      addTearDown(f.close);
      final oldToken = f.main.auth.currentSession!.accessToken;
      expect(f.identity.permit, isNull);
      final permit = await f.verify();
      expect(f.exchanges, 1);
      expect(f.main.auth.currentSession!.accessToken, oldToken);
      expect(
        () => permit.check(recoveryOther, permit.originalVault),
        throwsStateError,
      );
      expect(
        () => permit.check(recoveryOwner, 'other-vault'),
        throwsStateError,
      );
      permit.check(recoveryOwner, permit.originalVault);
      permit.consume(recoveryOwner, permit.originalVault);
      expect(
        () => permit.check(recoveryOwner, permit.originalVault),
        throwsStateError,
      );
      await expectLater(
        f.identity.verifyCode('owner@example.test', '12345678'),
        throwsStateError,
      );
    },
  );

  test(
    'a matching-looking email cannot recover a different Auth UUID',
    () async {
      final f = RecoveryAuthFixture()..returnedOwner = recoveryOther;
      await f.initialize();
      addTearDown(f.close);
      final oldToken = f.main.auth.currentSession!.accessToken;
      await f.identity.sendCode('owner@example.test');
      await expectLater(
        f.identity.verifyCode('owner@example.test', '12345678'),
        throwsA(isA<AccountIdentityMismatch>()),
      );
      expect(f.identity.permit, isNull);
      expect(f.main.auth.currentUser!.id, recoveryOwner);
      expect(f.main.auth.currentSession!.accessToken, oldToken);
    },
  );

  test(
    'getUser mismatch and expired proof fail before financial access',
    () async {
      final f = RecoveryAuthFixture()..checkedOwner = recoveryOther;
      await f.initialize();
      addTearDown(f.close);
      await expectLater(f.verify(), throwsA(isA<AccountIdentityMismatch>()));
      expect(f.identity.permit, isNull);
      expect(f.pulls, isEmpty);
      final expired = RecoveryAuthFixture();
      await expired.initialize(lifetime: Duration.zero);
      addTearDown(expired.close);
      final permit = await expired.verify();
      await expectLater(permit.pull(), throwsStateError);
      expect(expired.pulls, isEmpty);
    },
  );

  test(
    'invalidation and live account switch invalidate an otherwise fresh proof',
    () async {
      final f = RecoveryAuthFixture();
      await f.initialize();
      addTearDown(f.close);
      final permit = await f.verify();
      permit.invalidate();
      await expectLater(permit.pull(), throwsStateError);
      final another = await f.verify();
      await f.main.auth.signOut();
      await expectLater(another.pull(), throwsStateError);
      expect(f.pulls, isEmpty);
    },
  );
}
