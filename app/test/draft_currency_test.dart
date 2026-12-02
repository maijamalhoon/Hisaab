import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/ui/design.dart';
import 'package:hisaab/ui/forms.dart';
import 'package:hisaab/ui/budgets_page.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_canonical_server.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  WidgetController.hitTestWarningShouldBeFatal = true;

  for (final form in ['account', 'bill', 'budget']) {
    testWidgets(
      'an open USD $form draft is never recorded as PKR after bootstrap',
      (tester) async {
        final a = await FinanceController.attach(
          HisaabDatabase(NativeDatabase.memory()),
        );
        final b = await FinanceController.attach(
          HisaabDatabase(NativeDatabase.memory()),
        );
        addTearDown(() async {
          await a.close();
          a.dispose();
          await b.close();
          b.dispose();
        });
        final server = FakeCanonicalServer();
        a.connectSync(server, automatic: false);
        await a.addAccount(
          'PKR bank',
          AccountKind.bank,
          BigInt.from(100000),
          FinanceController.today(),
        );
        await a.sync!.run();
        await b.setCurrency('USD');
        b.connectSync(server, automatic: false);
        await tester.pumpWidget(
          MaterialApp(
            theme: hisaabTheme(Brightness.light),
            home: form == 'budget'
                ? BudgetsPage(controller: b)
                : Builder(
                    builder: (context) => Scaffold(
                      body: TextButton(
                        onPressed: () => form == 'account'
                            ? accountForm(context, b)
                            : billForm(context, b),
                        child: const Text('Open'),
                      ),
                    ),
                  ),
          ),
        );
        Future<void> tap(String label) async {
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pumpAndSettle();
          await tester.ensureVisible(find.text(label).first);
          await tester.pumpAndSettle();
          await tester.tap(find.text(label).first);
          await tester.pumpAndSettle();
        }

        await tap(form == 'budget' ? 'Set limit' : 'Open');
        await tester.pumpAndSettle();
        if (form != 'budget') {
          await tester.enterText(
            find.byKey(
              Key(form == 'account' ? 'account-name' : 'obligation-title'),
            ),
            'Dollar draft',
          );
        }
        await tester.enterText(
          find.byKey(
            Key(switch (form) {
              'account' => 'account-balance',
              'bill' => 'obligation-amount',
              _ => 'budget-limit',
            }),
          ),
          '500',
        );
        expect(find.text('USD '), findsOneWidget);
        await b.sync!.run();
        expect(b.state.currencyCode, 'PKR');
        await tap(switch (form) {
          'account' => 'Add account',
          'bill' => 'Review entry',
          _ => 'Save limit',
        });
        if (form == 'bill') await tap('Record');
        expect(b.state.accounts.values.map((a) => a.name), ['PKR bank']);
        expect(b.state.obligations, isEmpty);
        expect(b.state.budgetRules, isEmpty);
        expect(
          find.textContaining('without relabeling amounts'),
          findsOneWidget,
        );
        expect(find.text('USD '), findsOneWidget);
        expect(find.text('500'), findsOneWidget);
        expect(
          (await b.database.select(b.database.outboxTable).get()).map(
            (r) => r.commandKind,
          ),
          ['set_currency'],
        );
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
