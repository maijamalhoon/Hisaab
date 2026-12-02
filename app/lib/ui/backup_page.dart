import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../application/finance_controller.dart';
import '../data/backup_files.dart';
import '../data/portable_backup.dart';
import 'design.dart';

String _sealBackup((String, String) input) =>
    BackupCipher.seal(input.$1, input.$2);
String _openBackup((String, String) input) =>
    BackupCipher.open(input.$1, input.$2);

class BackupPage extends StatefulWidget {
  const BackupPage({
    super.key,
    required this.controller,
    this.files = const DeviceBackupFiles(),
  });
  final FinanceController controller;
  final BackupFiles files;

  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  bool _busy = false;
  String? _error;
  final _scroll = ScrollController();
  FinanceController get c => widget.controller;
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy || c.saving) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is BackupProblem ? error.message : 'Could not finish. Your financial records were kept. Please retry.',
        );
        if (_scroll.hasClients) _scroll.jumpTo(0);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _saved(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _create() => _run(() async {
    final key = BackupCipher.newRecoveryKey();
    var storedKey = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Keep your recovery key'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.key_rounded,
                  size: 48,
                  color: HisaabColors.violet,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Save this key separately from the backup. Hisaab cannot recover a lost key.',
                ),
                const SizedBox(height: 16),
                SelectableText(
                  key,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 15),
                ),
                const SizedBox(height: 16),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('I saved my recovery key'),
                  value: storedKey,
                  onChanged: (value) =>
                      update(() => storedKey = value ?? false),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: storedKey ? () => Navigator.pop(context, true) : null,
              child: const Text('Save backup'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    final snapshot = await c.portableBackup.snapshot();
    final encrypted = await compute(_sealBackup, (snapshot, key));
    if (await widget.files.save(
      'Hisaab-${FinanceController.today()}.hisaab',
      encrypted,
    )) {
      _saved('Encrypted backup saved');
    }
  });

  Future<void> _export() => _run(() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Export a readable copy?'),
        content: const Text(
          'This HTML file includes balances, names and full history. Anyone with the file can read it. It cannot restore your app.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Export'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final report = await c.portableBackup.readableReport();
    if (await widget.files.save(
      'Hisaab-${FinanceController.today()}.html',
      report,
    )) {
      _saved('Readable export saved');
    }
  });

  Future<void> _restore() => _run(() async {
    final encrypted = await widget.files.pickBackup();
    if (encrypted == null || !mounted) return;
    final key = await showDialog<String>(
      context: context,
      builder: (_) => const _RecoveryKeyDialog(),
    );
    if (key == null) return;
    final plain = await compute(_openBackup, (encrypted, key));
    final preview = await c.portableBackup.preview(plain);
    if (preview.alreadyPresent) {
      throw const BackupProblem(
        'These records are already on this device. Nothing was imported.',
      );
    }
    if (preview.targetHasRecords) {
      throw const BackupProblem(
        'Restore needs an empty financial space. Your current records were kept.',
      );
    }
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Your backup, ready'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.inventory_2_rounded,
                size: 48,
                color: HisaabColors.violet,
              ),
              const SizedBox(height: 16),
              Text(
                preview.currency,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              _count(
                Icons.account_balance_wallet_rounded,
                'Accounts',
                preview.counts['accounts_table'] ?? 0,
              ),
              _count(
                Icons.people_alt_rounded,
                'People',
                preview.counts['people_table'] ?? 0,
              ),
              _count(
                Icons.receipt_long_rounded,
                'History records',
                preview.counts['ledger_entries_table'] ?? 0,
              ),
              _count(
                Icons.handshake_rounded,
                'Debts and bills',
                preview.counts['obligations_table'] ?? 0,
              ),
              const SizedBox(height: 12),
              const Text(
                'Original history, profile and selected photos are preserved in new encrypted backups. Re-enable reminders after restoring.',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await c.restoreBackup(preview);
    _saved('Your records are restored');
  });

  Widget _count(IconData icon, String label, int count) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon),
    title: Text(label),
    trailing: Text('$count'),
  );

  Widget _action(
    IconData icon,
    Color color,
    String title,
    String detail,
    VoidCallback action,
  ) => ListTile(
    contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
    leading: CircleAvatar(
      backgroundColor: color,
      child: Icon(icon, color: HisaabColors.ink),
    ),
    title: Text(title),
    subtitle: Text(detail),
    trailing: const Icon(Icons.chevron_right_rounded),
    enabled: !_busy && !c.saving,
    onTap: _busy || c.saving ? null : action,
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('Backup & export')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.all(24),
              children: [
                if (_busy)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 16),
                    child: LinearProgressIndicator(),
                  ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Semantics(
                      liveRegion: true,
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ),
                Surface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: CircleAvatar(
                          backgroundColor: HisaabColors.mint,
                          radius: 32,
                          child: Icon(
                            Icons.shield_rounded,
                            size: 34,
                            color: HisaabColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Your safe copy',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Encrypted. Only your recovery key unlocks it.',
                      ),
                      const SizedBox(height: 22),
                      FilledButton.icon(
                        onPressed: _busy || c.saving ? null : () => _create(),
                        icon: const Icon(Icons.file_download_outlined),
                        label: const Text('Save backup'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Surface(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  child: Column(
                    children: [
                      _action(
                        Icons.restore_rounded,
                        HisaabColors.mango,
                        'Restore backup',
                        'Preview first. Restore into an empty space.',
                        () => _restore(),
                      ),
                      _action(
                        Icons.description_rounded,
                        HisaabColors.pink,
                        'Readable export',
                        'Balances and complete history in one HTML file.',
                        () => _export(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _RecoveryKeyDialog extends StatefulWidget {
  const _RecoveryKeyDialog();
  @override
  State<_RecoveryKeyDialog> createState() => _RecoveryKeyDialogState();
}

class _RecoveryKeyDialogState extends State<_RecoveryKeyDialog> {
  final _input = TextEditingController();
  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Unlock your backup'),
    content: TextField(
      controller: _input,
      autofocus: true,
      obscureText: true,
      autocorrect: false,
      enableSuggestions: false,
      decoration: const InputDecoration(labelText: 'Recovery key'),
      onSubmitted: (value) => Navigator.pop(context, value.trim()),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _input.text.trim()),
        child: const Text('Preview'),
      ),
    ],
  );
}
