import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hisaab/application/finance_controller.dart';
import 'package:hisaab/data/local_database.dart';
import 'package:hisaab/domain/models.dart';
import 'package:hisaab/ui/forms.dart';

void main() {
  for (final createPerson in [true, false]) {
    testWidgets(
      createPerson
          ? 'R09 inline creation selects and records against the new person'
          : 'cancelling inline creation preserves the selected person and draft',
      (tester) async {
        tester.view.physicalSize = const Size(420, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final c = await FinanceController.attach(
          HisaabDatabase(NativeDatabase.memory()),
        );
        addTearDown(() async {
          await c.close();
          c.dispose();
        });
        await c.addAccount(
          'Bank',
          AccountKind.bank,
          BigInt.from(100000),
          FinanceController.today(),
        );
        final existingId = await c.addPerson('Existing person', '');
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => entryForm(
                    context,
                    c,
                    kind: MovementKind.lend,
                    personId: existingId,
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byKey(const Key('entry-amount')), '100');
        await tester.ensureVisible(find.text('Add someone'));
        await tester.tap(find.text('Add someone'));
        await tester.pumpAndSettle();
        if (createPerson) {
          await tester.enterText(
            find.byKey(const Key('person-name')),
            'New friend',
          );
          await tester.ensureVisible(
            find.widgetWithText(FilledButton, 'Add person'),
          );
          await tester.tap(find.widgetWithText(FilledButton, 'Add person'));
        } else {
          await tester.tap(find.byTooltip('Close').last);
        }
        await tester.pumpAndSettle();
        final expectedId = createPerson
            ? c.state.people.values
                  .singleWhere((p) => p.name == 'New friend')
                  .id
            : existingId;
        final personField = tester.widget<DropdownButtonFormField<String>>(
          find.byKey(ValueKey<String?>(expectedId)),
        );
        expect(personField.initialValue, expectedId);
        expect(c.state.people, hasLength(createPerson ? 2 : 1));
        expect(c.state.obligations, isEmpty);
        await tester.ensureVisible(find.text('Review entry'));
        await tester.tap(find.text('Review entry'));
        await tester.pumpAndSettle();
        final dialog = find.byType(AlertDialog);
        expect(
          find.descendant(
            of: dialog,
            matching: find.text(
              createPerson ? 'New friend' : 'Existing person',
            ),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: dialog,
            matching: find.text(
              createPerson ? 'Existing person' : 'New friend',
            ),
          ),
          findsNothing,
        );
        await tester.tap(find.widgetWithText(FilledButton, 'Record'));
        await tester.pumpAndSettle();
        final saved = await c.database.loadLedgerState(
          vaultId: FinanceController.vaultId,
        );
        expect(saved.obligations.values.single.personId, expectedId);
        expect(
          saved.obligations.values.single.remainingMinor,
          BigInt.from(10000),
        );
        expect(saved.accounts.values.single.balanceMinor, BigInt.from(90000));
        if (createPerson) {
          expect(saved.personSummary(existingId).allSettled, isTrue);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
