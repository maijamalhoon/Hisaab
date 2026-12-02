import 'package:material_ui/material_ui.dart';

import '../application/finance_controller.dart';
import 'detail_pages.dart';
import 'forms.dart';
import 'design.dart';

class ManageRecordsPage extends StatelessWidget {
  const ManageRecordsPage({super.key, required this.controller});
  final FinanceController controller;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => Scaffold(
      appBar: AppBar(title: const Text('Manage records')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          SectionTitle(
            'Accounts',
            action: 'Add account',
            onAction: () => accountForm(context, controller),
          ),
          if (controller.state.accounts.isEmpty)
            const VisualFact(
              icon: Icons.account_balance_wallet_outlined,
              label: 'No accounts',
            ),
          for (final a in controller.state.accounts.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                backgroundColor: accountColor(a.kind),
                foregroundColor: HisaabColors.ink,
                child: Icon(accountIcon(a.kind)),
              ),
              title: Text(a.name),
              subtitle: a.archived ? const Text('Archived') : null,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) =>
                      AccountPage(controller: controller, accountId: a.id),
                ),
              ),
              trailing: IconButton(
                tooltip: 'Edit account',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => editRecordForm(context, controller, a),
              ),
            ),
          SectionTitle(
            'People',
            action: 'Add person',
            onAction: () => personForm(context, controller),
          ),
          if (controller.state.people.isEmpty)
            const VisualFact(
              icon: Icons.people_outline_rounded,
              label: 'No people',
            ),
          for (final p in controller.state.people.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: PersonAvatar(p),
              title: Text(p.name),
              subtitle: p.archived ? const Text('Archived') : null,
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) =>
                      PersonPage(controller: controller, personId: p.id),
                ),
              ),
              trailing: IconButton(
                tooltip: 'Edit person',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => editRecordForm(context, controller, p),
              ),
            ),
          SectionTitle(
            'Categories',
            action: 'Add category',
            onAction: () => _addCategory(context),
          ),
          for (final c in controller.state.categories.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                child: Icon(
                  c.id == 'cat_food'
                      ? Icons.restaurant_rounded
                      : Icons.category_outlined,
                ),
              ),
              title: Text(c.name),
              subtitle: c.archived ? const Text('Archived') : null,
              trailing: const Icon(Icons.edit_outlined),
              onTap: () => editRecordForm(context, controller, c),
            ),
        ],
      ),
    ),
  );
  Future<void> _addCategory(BuildContext context) async {
    final name = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add category'),
        content: TextField(
          controller: name,
          maxLength: 40,
          decoration: const InputDecoration(labelText: 'Name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, name.text),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    // Controllers outlive the closing dialog animation.
    if (result != null) {
      try {
        await controller.addCategory(
          operationId: FinanceController.newId(),
          name: result,
        );
      } catch (e) {
        if (context.mounted) showFailure(context, e);
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 300));
    name.dispose();
  }
}
