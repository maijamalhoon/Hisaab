import 'package:material_ui/material_ui.dart';

import '../application/finance_controller.dart';
import 'design.dart';
import 'backup_page.dart';

class AccountDataPage extends StatefulWidget {
  const AccountDataPage({super.key, required this.controller, this.signOut});
  final FinanceController controller;
  final Future<void> Function()? signOut;
  @override
  State<AccountDataPage> createState() => _AccountDataPageState();
}

class _AccountDataPageState extends State<AccountDataPage> {
  final _confirmation = TextEditingController();
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Account & data')),
    body: ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(
          'Your data, your choice.',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 16),
        const Text(
          'Account sign-in verifies your identity. A forgotten app PIN cannot recover unsynced records without a surviving device key or encrypted backup and its recovery key.',
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Backup & export'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => BackupPage(controller: widget.controller),
            ),
          ),
        ),
        const SectionTitle('Delete account'),
        const Text(
          'Service access is revoked immediately after confirmation. Financial and profile records are removed from the active service. Remaining service copies and backups must be purged within 30 days. This device clears its copy. Other offline devices clear or lose access when they reconnect; files you exported remain under your control.',
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _confirmation,
          enabled: !_busy,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Type DELETE to confirm',
          ),
        ),
        const SizedBox(height: 16),
        if (_error != null)
          Semantics(
            liveRegion: true,
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        if (_busy) const LinearProgressIndicator(),
        FilledButton(
          onPressed:
              _busy ||
                  _confirmation.text != 'DELETE' ||
                  widget.controller.sync == null
              ? null
              : () async {
                  final yes = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Permanently delete your account?'),
                      content: const Text(
                        'This cannot be undone. Keep any backup you want before continuing.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Keep account'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Delete account'),
                        ),
                      ],
                    ),
                  );
                  if (yes != true || !mounted) return;
                  setState(() {
                    _busy = true;
                    _error = null;
                  });
                  try {
                    await widget.controller.deleteAccount();
                    await widget.signOut?.call();
                  } catch (_) {
                    if (mounted) {
                      setState(
                        () => _error = 'Deletion could not finish on this device. Check your connection and try again.',
                      );
                    }
                  } finally {
                    if (mounted) setState(() => _busy = false);
                  }
                },
          child: const Text('Delete account'),
        ),
        if (widget.controller.sync == null)
          const Text(
            'Connect your signed-in account before requesting service deletion.',
          ),
      ],
    ),
  );
}
