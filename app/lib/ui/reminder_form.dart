import 'package:material_ui/material_ui.dart';

import '../application/finance_controller.dart';
import 'design.dart';

Future<void> reminderForm(
  BuildContext context,
  FinanceController controller,
  String obligationId,
) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  builder: (_) => _ReminderForm(controller, obligationId),
);

class _ReminderForm extends StatefulWidget {
  const _ReminderForm(this.controller, this.obligationId);
  final FinanceController controller;
  final String obligationId;
  @override
  State<_ReminderForm> createState() => _ReminderFormState();
}

class _ReminderFormState extends State<_ReminderForm> {
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rows = await widget.controller.database
        .select(widget.controller.database.remindersTable)
        .get();
    final existing = rows
        .where((r) => r.obligationId == widget.obligationId && r.enabled)
        .firstOrNull;
    if (existing != null && mounted) {
      setState(() {
        final at = DateTime.parse(existing.remindAtIso).toLocal();
        if (at.isAfter(DateTime.now())) _at = at;
        _details = existing.showDetailsOnLockScreen;
      });
    }
  }

  DateTime _at = DateTime.now().add(const Duration(hours: 1));
  bool _details = false, _busy = false;
  String? _error;
  Future<void> _pick() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _at,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 5),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_at),
    );
    if (time != null && mounted) {
      setState(
        () => _at = DateTime(
          date.year,
          date.month,
          date.day,
          time.hour,
          time.minute,
        ),
      );
    }
  }

  Future<void> _save({bool cancel = false}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (cancel) {
        await widget.controller.disableReminder(widget.obligationId);
      } else {
        await widget.controller.setReminder(
          widget.obligationId,
          _at,
          details: _details,
        );
      }
      if (mounted) {
        showSaved(context, cancel ? 'Reminder removed' : 'Reminder updated');
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not update the reminder. Check notification permission and choose a future time.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_busy,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: HisaabEmblem(Icons.notifications_active_outlined),
          ),
          const SizedBox(height: 16),
          Text(
            'A little nudge.',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Remind me'),
            subtitle: Text(
              '${MaterialLocalizations.of(context).formatMediumDate(_at)} · ${TimeOfDay.fromDateTime(_at).format(context)}',
            ),
            trailing: const Icon(Icons.edit_calendar_outlined),
            onTap: _busy ? null : _pick,
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final minutes in [30, 60, 1440])
                ActionChip(
                  label: Text(
                    minutes == 1440
                        ? 'Tomorrow'
                        : minutes == 60
                        ? 'In 1 hour'
                        : 'In 30 min',
                  ),
                  onPressed: _busy
                      ? null
                      : () => setState(
                          () => _at = DateTime.now().add(
                            Duration(minutes: minutes),
                          ),
                        ),
                ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Include payment details'),
            subtitle: const Text(
              'Names and amounts may appear in notifications.',
            ),
            value: _details,
            onChanged: _busy
                ? null
                : (value) => setState(() => _details = value),
          ),
          Text(
            'Android may deliver later to save battery. Your due list stays available.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (_error != null)
            Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _busy ? null : () => _save(),
            child: Text(_busy ? 'Saving…' : 'Save reminder'),
          ),
          TextButton(
            onPressed: _busy ? null : () => _save(cancel: true),
            child: const Text('Turn off reminder'),
          ),
        ],
      ),
    ),
  );
}
