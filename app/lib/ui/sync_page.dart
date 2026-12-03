import '../domain/money.dart';

import 'package:material_ui/material_ui.dart';

import '../application/finance_controller.dart';
import 'design.dart';
import 'forms.dart';
import 'backup_page.dart';
import '../domain/models.dart';

String _reviewLabel(String reason) {
  if (reason.contains('currency')) return 'Currency mismatch';
  if (reason.contains('changed')) return 'Details changed';
  if (reason.contains('archived')) return 'Archived record';
  if (reason.contains('balance') || reason.contains('remaining')) {
    return 'Check amount';
  }
  return 'Review required';
}

class SyncPage extends StatelessWidget {
  const SyncPage({super.key, required this.controller});
  final FinanceController controller;
  @override
  Widget build(BuildContext context) {
    final sync = controller.sync;
    if (sync == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Sync & review')),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Stored on this device',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            const VisualFact(
              icon: Icons.phone_android_rounded,
              label: 'Device only',
            ),
          ],
        ),
      );
    }
    return ListenableBuilder(
      listenable: sync,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Sync & review')),
        body: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              sync.busy
                  ? 'Syncing...'
                  : sync.syncNotReady
                  ? 'Sync not enabled'
                  : sync.historyNeedsReview
                  ? 'History needs review'
                  : sync.reviewCount > 0
                  ? sync.reviewCount == 1
                        ? 'Review a change'
                        : 'Review your changes'
                  : sync.error != null
                  ? 'Offline'
                  : sync.pendingCount > 0
                  ? 'Waiting to sync'
                  : sync.lastSuccess == null
                  ? 'Ready to sync'
                  : 'Up to date',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Text(
              '${sync.pendingCount} pending · ${sync.reviewCount} to review',
            ),
            if (sync.historyNeedsReview)
              const VisualFact(
                icon: Icons.history_rounded,
                label: 'Device copy kept',
                value: 'Save a backup · Contact support',
              ),
            if (sync.syncNotReady)
              const VisualFact(
                icon: Icons.phone_android_rounded,
                label: 'New entries stay here',
                value: 'Until account sync is enabled',
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: sync.busy ? null : sync.run,
              icon: const Icon(Icons.sync_rounded),
              label: const Text('Sync now'),
            ),
            if (sync.busy) const LinearProgressIndicator(),
            if (sync.historyNeedsReview)
              OutlinedButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => BackupPage(controller: controller),
                  ),
                ),
                icon: const Icon(Icons.backup_outlined),
                label: const Text('Save backup'),
              ),
            if (sync.recoveryEpoch != null)
              OutlinedButton(
                onPressed: () async {
                  final yes = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Resume sync?'),
                      content: const VisualFact(
                        icon: Icons.cloud_sync_outlined,
                        label: 'Resync device changes',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Keep device copy'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Resume'),
                        ),
                      ],
                    ),
                  );
                  if (yes == true) await sync.acceptRecovery();
                },
                child: const Text('Resume sync'),
              ),
            FutureBuilder(
              future: sync.listReviews(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Text('Review unavailable · Retry sync');
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final reviews = snapshot.data!;
                if (reviews.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: VisualFact(
                      icon: sync.error != null
                          ? Icons.cloud_off_outlined
                          : sync.pendingCount > 0
                          ? Icons.cloud_upload_outlined
                          : Icons.cloud_done_outlined,
                      label: sync.error != null
                          ? 'Device copy kept'
                          : sync.pendingCount > 0
                          ? 'Entries pending'
                          : 'All clear',
                    ),
                  );
                }
                return Column(
                  children: [
                    for (final row in reviews)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Surface(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              VisualFact(
                                icon: Icons.sync_problem_rounded,
                                label: _reviewLabel(row.reason),
                              ),
                              const SizedBox(height: 12),
                              Builder(
                                builder: (context) {
                                  final p = row.payload;
                                  final obligation =
                                      controller
                                          .state
                                          .obligations[p['obligationId'] ??
                                          p['billId']];
                                  final amount =
                                      p['amountMinor'] ??
                                      p['valueMinor'] ??
                                      p['limitMinor'];
                                  final account = controller
                                      .state
                                      .accounts[p['accountId'] ?? p['id']];
                                  final person =
                                      controller.state.people[p['personId'] ??
                                          obligation?.personId ??
                                          p['id']];
                                  final category = controller
                                      .state
                                      .categories[p['categoryId'] ?? p['id']];
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      if (p['name'] is String)
                                        Text(
                                          p['name'] as String,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleMedium,
                                        ),
                                      if (amount is String)
                                        Text(
                                          controller.hideAmounts
                                              ? '••••'
                                              : MoneyCodec.format(
                                                  BigInt.parse(amount),
                                                  spec: CurrencySpec.byCode(
                                                    p['_currency'] as String? ??
                                                        controller
                                                            .state
                                                            .currencyCode,
                                                  ),
                                                  includeCode: true,
                                                ),
                                        ),
                                      if (p['valueMinor'] != null)
                                        const Text(
                                          'Intended total balance/value',
                                        ),
                                      if (p['limitMinor'] != null)
                                        const Text('Intended monthly limit'),
                                      if (account != null) Text(account.name),
                                      if (person != null) Text(person.name),
                                      if (category != null) Text(category.name),
                                      if (row.kind == 'forgive_obligation')
                                        const Text(
                                          'Intended noncash write-off',
                                        ),
                                      if (obligation != null &&
                                          obligation.title.isNotEmpty)
                                        Text(obligation.title),
                                      if (p['reason'] is String)
                                        Text(p['reason'] as String),
                                      if (p['month'] is String)
                                        Text(p['month'] as String),
                                      if (p['archived'] is bool)
                                        Text(
                                          p['archived'] == true
                                              ? 'Intended: archive'
                                              : 'Intended: active',
                                        ),
                                      if (p['date'] is String)
                                        Text(p['date'] as String),
                                      if (p['note'] is String &&
                                          (p['note'] as String).isNotEmpty)
                                        Text(p['note'] as String),
                                    ],
                                  );
                                },
                              ),
                              TextButton(
                                onPressed: () async {
                                  try {
                                    await sync.dismiss(row.operationId);
                                  } catch (e) {
                                    if (context.mounted) {
                                      showFailure(context, e);
                                    }
                                  }
                                },
                                child: const Text('Keep online version'),
                              ),
                              TextButton(
                                onPressed: () async {
                                  final kind = MovementKind.values
                                      .where((k) => k.name == row.kind)
                                      .firstOrNull;
                                  final p = row.payload;
                                  if (p['_currency'] != null &&
                                      p['_currency'] !=
                                          controller.state.currencyCode) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('Currency mismatch'),
                                      ),
                                    );
                                    return;
                                  }
                                  if (kind == null ||
                                      p['amountMinor'] is! String) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Open current record to edit',
                                        ),
                                      ),
                                    );
                                    return;
                                  }
                                  final recorded = await entryForm(
                                    context,
                                    controller,
                                    kind: kind,
                                    draft: LedgerEntry(
                                      id: 'draft',
                                      opId: 'draft',
                                      kind: LedgerEntryKind.expense,
                                      effectiveDate: p['date'] as String,
                                      amountMinor: BigInt.parse(
                                        p['amountMinor'] as String,
                                      ),
                                      accountId: p['accountId'] as String?,
                                      counterAccountId:
                                          p['toAccountId'] as String?,
                                      personId: p['personId'] as String?,
                                      categoryId: p['categoryId'] as String?,
                                      note: p['note'] as String? ?? '',
                                      recoverableMinor:
                                          p['recoverableMinor'] == null
                                          ? null
                                          : BigInt.parse(
                                              p['recoverableMinor'] as String,
                                            ),
                                    ),
                                  );
                                  if (recorded == true) {
                                    try {
                                      await sync.dismiss(row.operationId);
                                    } catch (_) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Saved · Review still open',
                                                ),
                                              ),
                                            );
                                      }
                                    }
                                  }
                                },
                                child: const Text('Record a revised entry'),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
