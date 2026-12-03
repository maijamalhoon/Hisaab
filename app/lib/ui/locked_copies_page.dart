import 'package:material_ui/material_ui.dart';

import '../application/finance_controller.dart';
import '../security/vault_registry.dart';
import 'backup_page.dart';
import 'device_lock_gate.dart';
import 'design.dart';

/// Old unsynced intent remains reachable with that copy's original PIN or
/// biometrics. Opening an old copy never starts sync or selects it as active.
class LockedCopiesPage extends StatefulWidget {
  const LockedCopiesPage({super.key, required this.owner});
  final String owner;
  @override
  State<LockedCopiesPage> createState() => _LockedCopiesPageState();
}

class _LockedCopiesPageState extends State<LockedCopiesPage> {
  late final _selection = VaultRegistry().read(widget.owner);
  bool _busy = false;
  String? _error;

  Future<void> _open(VaultSlot slot) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    FinanceController? copy;
    try {
      copy = await FinanceController.openSealedCopy(slot);
      if (!mounted) return;
      final opened = copy;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (context) => DeviceLockGate(
            lock: opened.deviceLock!,
            onExit: () => Navigator.of(context).pop(),
            child: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => BackupPage(
                  controller: opened,
                  allowLockedCopies: false,
                  allowRestore: false,
                  onExit: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Locked copy unavailable. Your records are kept.',
        );
      }
    } finally {
      await copy?.close();
      copy?.dispose();
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Locked copies')),
    body: SafeArea(
      child: FutureBuilder<VaultSelection>(
        future: _selection,
        builder: (context, snapshot) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const VisualFact(
              icon: Icons.lock_outline_rounded,
              label: 'Original PIN or biometrics',
            ),
            const SizedBox(height: 16),
            const Text(
              'Open an earlier copy to save a backup or readable export. It stays separate from your current copy and does not sync.',
            ),
            const SizedBox(height: 16),
            if (_busy || snapshot.connectionState == ConnectionState.waiting)
              const LinearProgressIndicator(),
            if (_error != null) Text(_error!),
            if (snapshot.hasError)
              const Text('Protected copy list unavailable. Records are kept.'),
            if (snapshot.hasData && snapshot.data!.sealed.isEmpty)
              const Text('No earlier locked copies'),
            if (snapshot.hasData)
              for (final (index, slot) in snapshot.data!.sealed.indexed)
                ListTile(
                  leading: const Icon(Icons.lock_rounded),
                  title: Text(
                    slot.id == VaultSlot.original(widget.owner).id
                        ? 'Original installation'
                        : 'Earlier copy ${index + 1}',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _busy ? null : () => _open(slot),
                ),
          ],
        ),
      ),
    ),
  );
}
