import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/auth/account_access.dart';
import 'package:hisaab/auth/account_gate.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/models.dart';
import 'package:material_ui/material_ui.dart';

class FakeAccess implements AccountAccess {
  final events = StreamController<String?>.broadcast(sync: true);
  String? current;
  int sends = 0, verifies = 0;
  Completer<void>? sendPending, verifyPending;
  Object? failure;
  @override
  String? get userId => current;
  @override
  Stream<String?> get identities => events.stream;
  void identify(String? value) {
    current = value;
    events.add(value);
  }

  @override
  Future<void> sendCode(String email) async {
    sends++;
    await sendPending?.future;
    if (failure != null) throw failure!;
  }

  @override
  Future<void> verifyCode(String email, String code) async {
    verifies++;
    await verifyPending?.future;
    if (failure != null) throw failure!;
  }

  @override
  Future<void> signOut() async {
    identify(null);
  }
}

class FakeGoogleAccess extends FakeAccess implements GoogleAccess {
  int launches = 0;
  Completer<void>? launchPending;
  Object? launchFailure;
  @override
  Future<void> signInGoogle() async {
    launches++;
    await launchPending?.future;
    if (launchFailure != null) throw launchFailure!;
  }
}

void main() {
  testWidgets('Google readiness stays independent from email readiness', (
    tester,
  ) async {
    final api = FakeGoogleAccess();
    addTearDown(api.events.close);
    await tester.pumpWidget(
      MaterialApp(
        home: EmailAccessPage(
          access: api,
          onDeviceAlpha: () {},
          emailReady: true,
        ),
      ),
    );
    await tester.tap(find.text('Continue with Google'));
    await tester.pump();
    expect(api.launches, 0);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Continue with email'),
          )
          .onPressed,
      isNotNull,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Google launch blocks duplicate and competing auth attempts', (
    tester,
  ) async {
    final api = FakeGoogleAccess()..launchPending = Completer<void>();
    addTearDown(api.events.close);
    await tester.pumpWidget(
      MaterialApp(
        home: EmailAccessPage(
          access: api,
          onDeviceAlpha: () {},
          emailReady: true,
          googleReady: true,
        ),
      ),
    );
    await tester.enterText(
      find.byKey(const Key('auth-email')),
      'a@example.test',
    );
    final staleSubmit = tester
        .widget<TextField>(find.byKey(const Key('auth-email')))
        .onSubmitted!;
    final staleContinue = tester
        .widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Continue with email'),
        )
        .onPressed!;
    await tester.tap(find.text('Continue with Google'));
    // The second tap can arrive before a rebuild disables the button.
    await tester.tap(find.text('Continue with Google'));
    staleSubmit('a@example.test');
    staleContinue();
    await tester.pump();
    expect(api.launches, 1);
    expect(find.text('Opening Google…'), findsOneWidget);
    await tester.tap(find.text('Continue with email'));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(api.sends, 0);
    api.launchPending!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.byKey(const Key('auth-email')), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('auth-email')))
          .controller!
          .text,
      'a@example.test',
    );
    // A cancelled external flow can be opened again with the draft retained.
    api.launchPending = null;
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(api.launches, 2);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('failed and late Google launches safely allow retry or unmount', (
    tester,
  ) async {
    final api = FakeGoogleAccess()..launchFailure = StateError('launch failed');
    addTearDown(api.events.close);
    await tester.pumpWidget(
      MaterialApp(
        home: EmailAccessPage(
          access: api,
          onDeviceAlpha: () {},
          googleReady: true,
        ),
      ),
    );
    await tester.tap(find.text('Continue with Google'));
    await tester.pumpAndSettle();
    expect(api.launches, 1);
    expect(find.text('Opening Google…'), findsNothing);
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Continue with Google'),
          )
          .onPressed,
      isNotNull,
    );
    api.launchPending = Completer<void>();
    await tester.tap(find.text('Continue with Google'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    api.launchPending!.complete();
    await tester.pump();
    expect(api.launches, 2);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'deleted vault reopening offers sign out without recreating records',
    (tester) async {
      final api = FakeAccess()..current = 'deleted-owner';
      addTearDown(api.events.close);
      await tester.pumpWidget(
        AccountGate(
          access: api,
          openVault: ({authenticatedOwnerId}) async =>
              throw DeletedVaultException(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Account deleted'), findsOneWidget);
      expect(find.text('Try again'), findsNothing);
      await tester.tap(find.text('Sign out'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('auth-email')), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  test(
    'OTP completion submits once; resend and invalid email are bounded',
    () async {
      final api = FakeAccess();
      final draft = EmailCodeDraft(api);
      addTearDown(draft.dispose);
      addTearDown(api.events.close);
      await draft.send('wrong');
      expect(api.sends, 0);
      await draft.send(' test@example.test ');
      expect(draft.email, 'test@example.test');
      await draft.send(draft.email);
      expect(api.sends, 1);
      await draft.codeChanged('123456');
      expect(api.verifies, 0);
      api.verifyPending = Completer();
      final attempt = draft.codeChanged('12345678');
      await draft.codeChanged('12345678');
      expect(api.verifies, 1);
      api.verifyPending!.complete();
      await attempt;
      await draft.codeChanged('12345678');
      expect(api.verifies, 1);
      await draft.codeChanged('123');
      await draft.codeChanged('87654321');
      expect(api.verifies, 2);
    },
  );
  test('failed sends do not show a sent screen and disposal does not retain a ticker', () async {
    final api = FakeAccess()..failure = StateError('synthetic failure');
    addTearDown(api.events.close);
    final draft = EmailCodeDraft(api);
    await draft.send('a@example.test');
    expect(draft.sent, isFalse);
    expect(draft.error, isNotNull);
    api.failure = null;
    api.sendPending = Completer();
    final pending = draft.send('a@example.test');
    draft.dispose();
    api.sendPending!.complete();
    await pending;
    expect(draft.sent, isFalse);
  });
  testWidgets(
    'pasted complete code verifies once and large text remains usable',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = FakeAccess();
      addTearDown(api.events.close);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: EmailAccessPage(
            access: api,
            onDeviceAlpha: () {},
            emailReady: true,
          ),
        ),
      );
      await tester.ensureVisible(find.byKey(const Key('auth-email')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('auth-email')),
        'test@example.test',
      );
      await tester.ensureVisible(find.text('Continue with email'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Continue with email'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('auth-code')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('auth-code')), '12345678');
      await tester.pumpAndSettle();
      expect(api.verifies, 1);
      await tester.enterText(find.byKey(const Key('auth-code')), '12345678');
      await tester.pump();
      expect(api.verifies, 1);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets(
    'switching identity unmounts old private routes; stale opens are discarded',
    (tester) async {
      tester.view.physicalSize = const Size(420, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final oldWarning = driftRuntimeOptions.dontWarnAboutMultipleDatabases;
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      addTearDown(
        () => driftRuntimeOptions.dontWarnAboutMultipleDatabases = oldWarning,
      );
      final api = FakeAccess();
      addTearDown(api.events.close);
      final pending = <String, Completer<FinanceController>>{};
      final opened = <String, FinanceController>{};
      Future<FinanceController> make(String owner) async {
        final c = await FinanceController.attach(
          HisaabDatabase(NativeDatabase.memory()),
          vaultIdentity: 'vault-$owner',
          ownerIdentity: owner,
        );
        await c.addAccount(
          'Private $owner',
          AccountKind.bank,
          BigInt.from(10000),
          FinanceController.today(),
        );
        opened[owner] = c;
        return c;
      }

      await tester.pumpWidget(
        AccountGate(
          access: api,
          openVault: ({authenticatedOwnerId}) {
            final id = authenticatedOwnerId!;
            return (pending[id] = Completer()).future;
          },
        ),
      );
      await tester.pumpAndSettle();
      api.identify('A');
      await tester.pump();
      await tester.pump();
      api.identify('B');
      await tester.pump();
      await tester.pump();
      pending['A']!.complete(await make('A'));
      await tester.pump();
      pending['B']!.complete(await make('B'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Money').last);
      await tester.pumpAndSettle();
      expect(find.text('Private B'), findsOneWidget);
      expect(find.text('Private A'), findsNothing);
      await tester.ensureVisible(find.text('Private B'));
      await tester.tap(find.text('Private B'));
      await tester.pumpAndSettle();
      expect(find.text('Correct balance'), findsOneWidget);
      api.identify(null);
      await tester.pumpAndSettle();
      expect(find.text('Private B'), findsNothing);
      expect(find.byKey(const Key('auth-email')), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(tester.takeException(), isNull);
    },
  );
}
