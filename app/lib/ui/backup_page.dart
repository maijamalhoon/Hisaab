import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../application/finance_controller.dart';
import '../data/backup_files.dart';
import '../data/portable_backup.dart';
import 'design.dart';
import 'locked_copies_page.dart';

String _sealBackup((String, String) input) =>
    BackupCipher.seal(input.$1, input.$2);
String _openBackup((String, String) input) =>
    BackupCipher.open(input.$1, input.$2);

class BackupPage extends StatefulWidget {
  const BackupPage({
    super.key,
    required this.controller,
    this.files = const DeviceBackupFiles(),
    this.allowLockedCopies = true,
    this.onExit,
    this.allowRestore = true,
  });
  final FinanceController controller;
  final BackupFiles files;
  final bool allowLockedCopies;
  final VoidCallback? onExit;
  final bool allowRestore;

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
          () => _error = error is BackupProblem
              ? error.message
              : 'Action failed · Retry',
        );
        if (_scroll.hasClients) _scroll.jumpTo(0);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _saved(String message) {
    if (!mounted) return;
    showSaved(context, message);
  }

  Future<void> _create() => _run(() async {
    final key = BackupCipher.newRecoveryKey();
    var storedKey = false;
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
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
                const VisualFact(
                  icon: Icons.key_rounded,
                  label: 'Save separately · no key recovery',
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
      useRootNavigator: false,
      builder: (context) => AlertDialog(
        title: const Text('Export a readable copy?'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            VisualFact(
              icon: Icons.lock_open_rounded,
              label: 'HTML · unencrypted',
            ),
            VisualFact(
              icon: Icons.restore_rounded,
              label: 'Export only · no restore',
            ),
          ],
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
      useRootNavigator: false,
      builder: (_) => const _RecoveryKeyDialog(),
    );
    if (key == null) return;
    final plain = await compute(_openBackup, (encrypted, key));
    final preview = await c.portableBackup.preview(plain);
    if (preview.alreadyPresent) {
      throw const BackupProblem('Already restored');
    }
    if (preview.targetHasRecords) {
      throw const BackupProblem('Restore requires an empty space');
    }
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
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
              const VisualFact(
                icon: Icons.notifications_off_outlined,
                label: 'Reminders off',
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
    VoidCallback action,
  ) => ListTile(
    contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
    leading: CircleAvatar(
      backgroundColor: color,
      child: Icon(icon, color: HisaabColors.ink),
    ),
    title: Text(title),
    trailing: const Icon(Icons.chevron_right_rounded),
    enabled: !_busy && !c.saving,
    onTap: _busy || c.saving ? null : action,
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Backup & export'),
        leading: widget.onExit == null
            ? null
            : BackButton(onPressed: widget.onExit),
      ),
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
                        child: HisaabEmblem(Icons.shield_rounded, size: 64),
                      ),
                      const SizedBox(height: 20),
                      const VisualFact(
                        icon: Icons.lock_outline_rounded,
                        label: 'Encrypted',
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
                      if (widget.allowRestore)
                        _action(
                          Icons.restore_rounded,
                          HisaabColors.mango,
                          'Restore backup',
                          () => _restore(),
                        ),
                      _action(
                        Icons.description_rounded,
                        HisaabColors.pink,
                        'Readable export',
                        () => _export(),
                      ),
                      if (widget.allowLockedCopies && !c.isDemo)
                        _action(
                          Icons.lock_outline_rounded,
                          HisaabColors.violet,
                          'Locked copies',
                          () async {
                            await Navigator.of(context).push<void>(
                              MaterialPageRoute(
                                builder: (_) =>
                                    LockedCopiesPage(owner: c.activeOwnerId),
                              ),
                            );
                          },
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
