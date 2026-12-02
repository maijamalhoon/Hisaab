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
        const VisualFact(
          icon: Icons.block_rounded,
          label: 'Access revoked immediately',
        ),
        const VisualFact(
          icon: Icons.auto_delete_outlined,
          label: 'Service copies · ≤30 days',
        ),
        const VisualFact(
          icon: Icons.file_present_outlined,
          label: 'Your exports remain',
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
                      content: const VisualFact(
                        icon: Icons.delete_forever_outlined,
                        label: 'Permanent',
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
                      setState(() => _error = 'Deletion failed · Retry');
                    }
                  } finally {
                    if (mounted) setState(() => _busy = false);
                  }
                },
          child: const Text('Delete account'),
        ),
        if (widget.controller.sync == null) const Text('Sign in to delete'),
      ],
    ),
  );
}
