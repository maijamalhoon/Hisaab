import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../application/finance_controller.dart';
import 'design.dart';
import 'interaction_feedback.dart';

enum SetupAction { account, person }

/// Choose intent before entering numbers; no financial record is written here.
Future<MovementKind?> chooseMoneyAction(
  BuildContext context, {
  bool hapticsEnabled = true,
  ValueChanged<SetupAction>? onSetupSelected,
}) async {
  final choice = await showModalBottomSheet<MovementKind>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (context) => _MoneyActions(onSetupSelected: onSetupSelected),
  );
  if (choice != null) {
    unawaited(touchFeedback(enabled: hapticsEnabled));
  }
  return choice;
}

class _MoneyActions extends StatelessWidget {
  const _MoneyActions({this.onSetupSelected});
  final ValueChanged<SetupAction>? onSetupSelected;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('What happened?', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 20),
        const _ActionGroup(
          label: 'Everyday money',
          actions: [
            (
              MovementKind.expense,
              'Spent',
              'Something you paid for',
              Icons.north_east_rounded,
              HisaabColors.mango,
            ),
            (
              MovementKind.income,
              'Earned',
              'Money coming in',
              Icons.south_west_rounded,
              HisaabColors.mint,
            ),
            (
              MovementKind.refund,
              'Got a refund',
              'Money returned by a merchant',
              Icons.undo_rounded,
              HisaabColors.mint,
            ),
            (
              MovementKind.transfer,
              'Moved',
              'Between your accounts',
              Icons.swap_horiz_rounded,
              Color(0xFFD9D0FF),
            ),
          ],
        ),
        const SizedBox(height: 22),
        const _ActionGroup(
          label: 'With someone',
          actions: [
            (
              MovementKind.recoverable,
              'Paid for someone',
              'Your share and what they owe you',
              Icons.receipt_long_rounded,
              HisaabColors.mango,
            ),
            (
              MovementKind.lend,
              'I lent money',
              'Someone owes you',
              Icons.call_made_rounded,
              Color(0xFFD9D0FF),
            ),
            (
              MovementKind.borrow,
              'I borrowed',
              'You owe someone',
              Icons.call_received_rounded,
              HisaabColors.pink,
            ),
            (
              MovementKind.receive,
              'Got repaid',
              'Receive an existing debt',
              Icons.south_west_rounded,
              HisaabColors.mint,
            ),
            (
              MovementKind.repay,
              'I repaid',
              'Pay back an existing debt',
              Icons.north_east_rounded,
              HisaabColors.mango,
            ),
          ],
        ),
        if (onSetupSelected != null) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            children: [
              for (final action in SetupAction.values)
                TextButton.icon(
                  onPressed: () {
                    onSetupSelected!(action);
                    Navigator.pop(context);
                  },
                  icon: Icon(
                    action == SetupAction.account
                        ? Icons.wallet_outlined
                        : Icons.person_add_alt_outlined,
                  ),
                  label: Text(
                    action == SetupAction.account
                        ? 'Add account'
                        : 'Add person',
                  ),
                ),
            ],
          ),
        ],
      ],
    ),
  );
}

class _ActionGroup extends StatelessWidget {
  const _ActionGroup({required this.label, required this.actions});
  final String label;
  final List<(MovementKind, String, String, IconData, Color)> actions;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.bodySmall),
      const SizedBox(height: 8),
      LayoutBuilder(
        builder: (context, constraints) {
          final grid =
              constraints.maxWidth >= 320 &&
              MediaQuery.textScalerOf(context).scale(14) <= 20;
          final width = grid
              ? (constraints.maxWidth - 10) / 2
              : constraints.maxWidth;
          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final action in actions)
                SizedBox(
                  width: width,
                  child: _ActionTile(action: action, grid: grid),
                ),
            ],
          );
        },
      ),
    ],
  );
}

class _ActionTile extends StatefulWidget {
  const _ActionTile({required this.action, this.grid = false});
  final (MovementKind, String, String, IconData, Color) action;
  final bool grid;
  @override
  State<_ActionTile> createState() => _ActionTileState();
}

class _ActionTileState extends State<_ActionTile> {
  bool _pressed = false;
  @override
  Widget build(BuildContext context) {
    final a = widget.action;
    return AnimatedScale(
      scale: _pressed && !MediaQuery.disableAnimationsOf(context) ? .96 : 1,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 110),
      child: Material(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onHighlightChanged: (v) => setState(() => _pressed = v),
          onTap: () => Navigator.pop(context, a.$1),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: widget.grid
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: a.$5,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              a.$4,
                              color: HisaabColors.ink,
                              size: 23,
                            ),
                          ),
                          const Icon(Icons.arrow_outward_rounded, size: 17),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        a.$2,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(a.$3, style: Theme.of(context).textTheme.bodySmall),
                    ],
                  )
                : Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: a.$5,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(a.$4, color: HisaabColors.ink, size: 22),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              a.$2,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              a.$3,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, size: 20),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
