import 'dart:ui' as ui;
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';

import 'package:material_ui/material_ui.dart';

import '../application/finance_controller.dart';
import '../domain/ledger_engine.dart';
import '../domain/models.dart';
import '../domain/money.dart';
import 'design.dart';
import 'avatar_catalog.dart';
import 'money_actions.dart';
import 'save_button.dart';
import 'interaction_feedback.dart';

part 'obligation_forms.dart';
part 'account_adjustment_form.dart';
part 'management_forms.dart';
part 'write_off_form.dart';

Future<void> accountForm(BuildContext context, FinanceController controller) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      isDismissible: false,
      enableDrag: false,
      builder: (_) => _AccountForm(controller),
    );

Future<String?> personForm(
  BuildContext context,
  FinanceController controller,
) => showModalBottomSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  isDismissible: false,
  enableDrag: false,
  builder: (_) => _PersonForm(controller),
);

Future<bool?> entryForm(
  BuildContext context,
  FinanceController controller, {
  MovementKind kind = MovementKind.expense,
  String? personId,
  String? accountId,
  String? obligationId,
  LedgerEntry? correction,
  LedgerEntry? draft,
}) => showModalBottomSheet<bool>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  isDismissible: false,
  enableDrag: false,
  builder: (_) => _EntryForm(
    controller,
    kind: kind,
    personId: personId,
    accountId: accountId,
    obligationId: obligationId,
    correction: correction,
    draft: draft,
  ),
);

String movementLabel(MovementKind kind) => switch (kind) {
  MovementKind.expense => 'Spent',
  MovementKind.refund => 'Got a refund',
  MovementKind.recoverable => 'Paid for someone',
  MovementKind.income => 'Earned',
  MovementKind.lend => 'I lent money',
  MovementKind.borrow => 'I borrowed',
  MovementKind.receive => 'Got repaid',
  MovementKind.repay => 'I repaid',
  MovementKind.transfer => 'Moved',
};

Future<void> _closeForm(BuildContext context, bool dirty) async {
  if (dirty) {
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard this draft?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard != true || !context.mounted) return;
  }
  if (context.mounted) Navigator.pop(context);
}

class _FormLayout extends StatelessWidget {
  const _FormLayout({
    required this.title,
    required this.dirty,
    required this.busy,
    required this.children,
  });
  final String title;
  final bool Function() dirty;
  final bool busy;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && !busy) _closeForm(context, dirty());
    },
    child: Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: HisaabLayout.formWidth),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: busy
                          ? null
                          : () => _closeForm(context, dirty()),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                ...children,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _AccountForm extends StatefulWidget {
  const _AccountForm(this.controller);
  final FinanceController controller;
  @override
  State<_AccountForm> createState() => _AccountFormState();
}

class _AccountFormState extends State<_AccountForm> {
  final _operationId = FinanceController.newId();
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _amount = TextEditingController();
  AccountKind _kind = AccountKind.bank;
  String _date = FinanceController.today();
  bool _busy = false;
  String? _error;
  late final String _currency;
  @override
  void initState() {
    super.initState();
    _currency = widget.controller.state.currencyCode;
  }

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final amount = MoneyCodec.parseMinorUnits(
        _amount.text,
        allowZero: true,
        allowNegative: _kind == AccountKind.bank,
      );
      await widget.controller.addAccount(
        _name.text,
        _kind,
        amount,
        _date,
        operationId: _operationId,
        currencyCode: _currency,
      );
      if (mounted) {
        showSaved(context);
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _FormLayout(
    title: 'Add an account',
    dirty: () => _name.text.isNotEmpty || _amount.text.isNotEmpty,
    busy: _busy,
    children: [
      Form(
        key: _form,
        child: Column(
          children: [
            TextFormField(
              key: const Key('account-name'),
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Account name',
                hintText: 'e.g. Everyday account',
              ),
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Give this account a name.' : null,
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<AccountKind>(
              initialValue: _kind,
              decoration: const InputDecoration(labelText: 'Type'),
              items: [
                for (final k in AccountKind.values)
                  DropdownMenuItem(value: k, child: Text(kindLabel(k))),
              ],
              onChanged: _busy ? null : (v) => setState(() => _kind = v!),
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const Key('account-balance'),
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: InputDecoration(
                labelText: 'Opening balance',
                prefixText: '$_currency ',
              ),
              validator: (v) => _amountError(
                v,
                allowZero: true,
                allowNegative: _kind == AccountKind.bank,
              ),
            ),
            const SizedBox(height: 10),
            _DateField(
              date: _date,
              onChanged: (v) => setState(() => _date = v),
            ),
          ],
        ),
      ),
      if (_error != null) _ErrorText(_error!),
      const SizedBox(height: 14),
      SaveButton(busy: _busy, label: 'Add account', onPressed: _save),
    ],
  );
}

class _PersonForm extends StatefulWidget {
  const _PersonForm(this.controller);
  final FinanceController controller;
  @override
  State<_PersonForm> createState() => _PersonFormState();
}

class _PersonFormState extends State<_PersonForm> {
  final _operationId = FinanceController.newId();
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _relationship = TextEditingController();
  late int _avatarSeed = _operationId.hashCode.abs() % 8;
  String _avatarColor = '#A798FF';
  String? _photo;
  bool _avatarChanged = false;
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _name.dispose();
    _relationship.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final personId = await widget.controller.addPerson(
        _name.text,
        _relationship.text,
        operationId: _operationId,
        avatarSeed: _avatarSeed,
        avatarColorHex: _avatarColor,
        photo: _photo,
      );
      if (mounted) {
        showSaved(context, 'Person added');
        Navigator.pop(context, personId);
      }
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _FormLayout(
    title: 'Add someone',
    dirty: () =>
        _name.text.isNotEmpty ||
        _relationship.text.isNotEmpty ||
        _photo != null ||
        _avatarChanged,
    busy: _busy,
    children: [
      AvatarEditor(
        seed: _avatarSeed,
        color: _avatarColor,
        photo: _photo,
        busy: _busy,
        onAvatar: (value) => setState(() {
          _avatarSeed = value;
          _photo = null;
          _avatarChanged = true;
        }),
        onColor: (value) => setState(() {
          _avatarColor = value;
          _avatarChanged = true;
        }),
        onRemove: () => setState(() => _photo = null),
        onPhoto: () async {
          try {
            final value = await _pickPrivatePhoto();
            if (mounted && value != null) setState(() => _photo = value);
          } catch (_) {
            if (mounted) {
              setState(() => _error = 'Photo · Max 3 MB');
            }
          }
        },
      ),
      const SizedBox(height: 16),
      Form(
        key: _form,
        child: Column(
          children: [
            TextFormField(
              key: const Key('person-name'),
              controller: _name,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Name'),
              validator: (v) =>
                  (v ?? '').trim().isEmpty ? 'Enter a name.' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _relationship,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Relationship (optional)',
                hintText: 'Friend, family…',
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      if (_error != null) _ErrorText(_error!),
      const SizedBox(height: 22),
      SaveButton(busy: _busy, label: 'Add person', onPressed: _save),
    ],
  );
}

class _EntryForm extends StatefulWidget {
  const _EntryForm(
    this.controller, {
    required this.kind,
    this.personId,
    this.accountId,
    this.obligationId,
    this.correction,
    this.draft,
  });
  final FinanceController controller;
  final MovementKind kind;
  final String? personId, accountId, obligationId;
  final LedgerEntry? correction, draft;
  @override
  State<_EntryForm> createState() => _EntryFormState();
}

class _EntryFormState extends State<_EntryForm> {
  late final String _currency;
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _recoverable = TextEditingController();
  final _note = TextEditingController();
  final _operationId = FinanceController.newId();
  late MovementKind _kind = widget.kind;
  late String? _person = widget.personId;
  late String? _account =
      widget.accountId ??
      widget.controller.state.accounts.values
          .where((a) => !a.archived)
          .firstOrNull
          ?.id;
  String? _toAccount;
  String? _category;
  String _date = FinanceController.today();
  Map<String, BigInt>? _customAllocations;
  String? _dueDate;
  bool _busy = false;
  String? _error;
  bool get _isSettlement =>
      _kind == MovementKind.receive || _kind == MovementKind.repay;
  bool get _isLoan =>
      _kind == MovementKind.lend || _kind == MovementKind.borrow;
  String _format(BigInt amount) =>
      MoneyCodec.format(amount, spec: CurrencySpec.byCode(_currency));
  bool get _needsPerson =>
      _kind == MovementKind.recoverable ||
      _isSettlement ||
      _kind == MovementKind.lend ||
      _kind == MovementKind.borrow;
  ObligationDirection get _direction => _kind == MovementKind.receive
      ? ObligationDirection.receivable
      : ObligationDirection.payable;
  BigInt get _parsedAmount {
    try {
      return MoneyCodec.parseMinorUnits(_amount.text);
    } catch (_) {
      return BigInt.zero;
    }
  }

  LedgerState get _recordingState {
    final original = widget.correction;
    if (original == null) return widget.controller.state;
    try {
      return widget.controller.state
          .reverseEntry(
            opId: 'preview',
            entryId: original.id,
            effectiveDate: _date,
            reversalId: 'preview_reversal',
          )
          .state;
    } catch (_) {
      return widget.controller.state;
    }
  }

  List<PaymentAllocation> get _allocations {
    if (!_isSettlement || _person == null) return [];
    if (_customAllocations != null) {
      return [
        for (final e in _customAllocations!.entries)
          if (e.value > BigInt.zero)
            PaymentAllocation(obligationId: e.key, amountMinor: e.value),
      ];
    }
    return _recordingState.suggestAllocations(
      personId: _person!,
      direction: _direction,
      amountMinor: _parsedAmount,
      preferredObligationId: widget.obligationId,
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    _recoverable.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _currency = widget.controller.state.currencyCode;
    final e = widget.correction ?? widget.draft;
    if (e != null) {
      _amount.text = MoneyCodec.toDecimalString(e.amountMinor);
      _note.text = e.note;
      _account =
          widget.controller.state.accounts[e.accountId]?.archived == false
          ? e.accountId
          : null;
      _toAccount = e.counterAccountId;
      _person = widget.controller.state.people[e.personId]?.archived == false
          ? e.personId
          : null;
      final category = widget.controller.state.effectiveCategoryOf(e);
      _category =
          widget.controller.state.categories[category]?.archived == false
          ? category
          : null;
      _dueDate = widget.controller.state.obligations[e.obligationId]?.dueDate;
      _date = e.effectiveDate;
      if (e.recoverableMinor != null) {
        _recoverable.text = MoneyCodec.toDecimalString(e.recoverableMinor!);
      }
    }
  }

  Future<void> _review() async {
    if (!_form.currentState!.validate()) return;
    final amount = _parsedAmount;
    final recoverable = _kind == MovementKind.recoverable
        ? MoneyCodec.parseMinorUnits(_recoverable.text)
        : BigInt.zero;
    final allocations = _allocations;
    final allocated = allocations.fold(
      BigInt.zero,
      (sum, a) => sum + a.amountMinor,
    );
    if (_isSettlement && (allocations.isEmpty || allocated > amount)) {
      setState(() => _error = 'Choose a valid allocation within this payment.');
      return;
    }
    final excess = _isSettlement ? amount - allocated : BigInt.zero;
    final controller = widget.controller;
    final reviewedState = controller.state;
    final accountId = _account!;
    final toAccountId = _toAccount;
    final personId = _person;
    final categoryId = _category;
    final date = _date;
    final dueDate = _dueDate;
    final note = _note.text.trim();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(movementLabel(_kind)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                MoneyCodec.format(amount, spec: CurrencySpec.byCode(_currency)),
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 14),
              if (_kind == MovementKind.transfer) ...[
                VisualFact(
                  icon: accountIcon(reviewedState.accounts[accountId]!.kind),
                  label: 'From',
                  value: reviewedState.accounts[accountId]!.name,
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: ExcludeSemantics(
                    child: Icon(Icons.arrow_downward_rounded, size: 20),
                  ),
                ),
                VisualFact(
                  icon: accountIcon(reviewedState.accounts[toAccountId]!.kind),
                  label: 'To',
                  value: reviewedState.accounts[toAccountId]!.name,
                ),
                const SizedBox(height: 14),
              ] else
                VisualFact(
                  icon: accountIcon(reviewedState.accounts[accountId]!.kind),
                  label: 'Account',
                  value: reviewedState.accounts[accountId]!.name,
                ),
              if (_needsPerson)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      PersonAvatar(reviewedState.people[personId]!, size: 36),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(reviewedState.people[personId]!.name),
                      ),
                    ],
                  ),
                ),
              if (widget.correction != null)
                const VisualFact(
                  icon: Icons.history_rounded,
                  label: 'Correction',
                ),
              if (_kind == MovementKind.expense ||
                  _kind == MovementKind.recoverable ||
                  _kind == MovementKind.refund)
                Text(
                  'Category: ${reviewedState.categories[categoryId]?.name ?? 'Uncategorized'}',
                ),
              Text('Date · ${friendlyDate(context, date)}'),
              if (_kind == MovementKind.recoverable) ...[
                const SizedBox(height: 12),
                VisualFact(
                  icon: Icons.receipt_long_outlined,
                  label: 'Your expense',
                  value: _format(amount - recoverable),
                ),
                VisualFact(
                  icon: Icons.south_west_rounded,
                  label: 'Owed to you',
                  value: _format(recoverable),
                ),
              ],
              if ((_isLoan || _kind == MovementKind.recoverable) &&
                  dueDate != null)
                Text('Due · $dueDate'),
              if (_isSettlement) ...[
                const SizedBox(height: 14),
                VisualFact(
                  icon: Icons.handshake_outlined,
                  label: 'Debt settled',
                  value: _format(allocated),
                ),
                if (excess > BigInt.zero)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: VisualFact(
                      icon: _kind == MovementKind.receive
                          ? Icons.north_east_rounded
                          : Icons.south_west_rounded,
                      label: _kind == MovementKind.receive
                          ? 'Extra · you owe'
                          : 'Extra · owed to you',
                      value: _format(excess),
                    ),
                  ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Edit'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(excess > BigInt.zero ? 'Confirm split' : 'Record'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await controller.record(
        kind: _kind,
        correctionEntryId: widget.correction?.id,
        accountId: accountId,
        amount: amount,
        date: date,
        personId: personId,
        categoryId: categoryId,
        toAccountId: toAccountId,
        dueDate: _isLoan || _kind == MovementKind.recoverable ? dueDate : null,
        recoverableAmount: _kind == MovementKind.recoverable
            ? recoverable
            : null,
        note: note,
        allocations: _isSettlement ? allocations : null,
        confirmExcess: excess > BigInt.zero,
        operationId: _operationId,
        currencyCode: _currency,
      );
      unawaited(touchFeedback(enabled: controller.hapticsEnabled, saved: true));
      if (mounted) {
        showSaved(context);
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editAllocations() async {
    final open =
        _recordingState.obligations.values
            .where(
              (o) =>
                  o.personId == _person &&
                  o.direction == _direction &&
                  !o.isBill &&
                  !o.isClosed,
            )
            .toList()
          ..sort((a, b) => a.createdSeq.compareTo(b.createdSeq));
    final values = {
      for (final a in _allocations) a.obligationId: a.amountMinor,
    };
    final fields = {
      for (final o in open)
        o.id: MoneyCodec.toDecimalString(values[o.id] ?? BigInt.zero),
    };
    final key = GlobalKey<FormState>();
    final changed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Allocate payment'),
        content: SizedBox(
          width: 360,
          child: Form(
            key: key,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final ob in open)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TextFormField(
                        initialValue: fields[ob.id],
                        onChanged: (value) => fields[ob.id] = value,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText: ob.title.isEmpty
                              ? 'Loan · ${ob.createdDate}'
                              : ob.title,
                          helperText: '${_format(ob.remainingMinor)} remaining',
                        ),
                        validator: (v) {
                          final error = _amountError(v, allowZero: true);
                          if (error != null) return error;
                          return MoneyCodec.parseMinorUnits(
                                    v!,
                                    allowZero: true,
                                  ) >
                                  ob.remainingMinor
                              ? 'More than remaining.'
                              : null;
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (key.currentState!.validate()) Navigator.pop(context, true);
            },
            child: const Text('Apply'),
          ),
        ],
      ),
    );
    if (changed == true && mounted) {
      setState(
        () => _customAllocations = {
          for (final e in fields.entries)
            e.key: MoneyCodec.parseMinorUnits(e.value, allowZero: true),
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final accounts = widget.controller.state.accounts.values
          .where((a) => !a.archived)
          .toList();
      final people = widget.controller.state.people.values
          .where((p) => !p.archived)
          .toList();
      final categories = widget.controller.state.categories.values
          .where((c) => !c.archived)
          .toList();
      var changedSelection = false;
      if (_account != null && !accounts.any((a) => a.id == _account)) {
        _account = null;
        changedSelection = true;
      }
      if (_toAccount != null && !accounts.any((a) => a.id == _toAccount)) {
        _toAccount = null;
        changedSelection = true;
      }
      if (_person != null && !people.any((p) => p.id == _person)) {
        _person = null;
        _customAllocations = null;
        changedSelection = true;
      }
      if (_category != null &&
          widget.controller.state.categories[_category]?.archived != false) {
        _category = null;
        changedSelection = true;
      }
      if (changedSelection) {
        _error = 'Selection changed · Choose again';
      }
      return _FormLayout(
        title: widget.correction == null
            ? movementLabel(_kind)
            : 'Correct entry',
        dirty: () =>
            _amount.text.isNotEmpty ||
            _note.text.isNotEmpty ||
            _dueDate != null,
        busy: _busy,
        children: [
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: _busy
                        ? null
                        : () async {
                            final selected = await chooseMoneyAction(
                              context,
                              hapticsEnabled: widget.controller.hapticsEnabled,
                            );
                            if (selected != null && mounted) {
                              setState(() {
                                _kind = selected;
                                _customAllocations = null;
                              });
                            }
                          },
                    child: const Text('Change action'),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('entry-amount'),
                  controller: _amount,
                  style: Theme.of(context).textTheme.headlineMedium,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Amount',
                    prefixText: '$_currency ',
                  ),
                  onChanged: (_) => setState(() => _customAllocations = null),
                  validator: _amountError,
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: _account,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: _kind == MovementKind.transfer
                        ? 'From account'
                        : 'Account',
                  ),
                  items: [
                    for (final a in accounts)
                      DropdownMenuItem(
                        value: a.id,
                        child: Text(a.name, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: _busy ? null : (v) => setState(() => _account = v),
                  validator: (v) => v == null ? 'Choose an account.' : null,
                ),
                if (accounts.isEmpty)
                  TextButton(
                    onPressed: () => accountForm(context, widget.controller),
                    child: const Text('Add an account'),
                  ),
                if (_kind == MovementKind.transfer) ...[
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: _toAccount,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'To account'),
                    items: [
                      for (final a in accounts)
                        DropdownMenuItem(value: a.id, child: Text(a.name)),
                    ],
                    onChanged: (v) => setState(() => _toAccount = v),
                    validator: (v) => v == null || v == _account
                        ? 'Choose a different account.'
                        : null,
                  ),
                ],
                if (_needsPerson) ...[
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    key: ValueKey(_person),
                    initialValue: _person,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Person'),
                    items: [
                      for (final p in people)
                        DropdownMenuItem(value: p.id, child: Text(p.name)),
                    ],
                    onChanged: (v) => setState(() {
                      _person = v;
                      _customAllocations = null;
                    }),
                    validator: (v) => v == null ? 'Choose a person.' : null,
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _busy
                          ? null
                          : () async {
                              final personId = await personForm(
                                context,
                                widget.controller,
                              );
                              if (mounted && personId != null) {
                                setState(() {
                                  _person = personId;
                                  _customAllocations = null;
                                });
                              }
                            },
                      child: const Text('Add someone'),
                    ),
                  ),
                ],
                if (_kind == MovementKind.recoverable) ...[
                  const SizedBox(height: 14),
                  TextFormField(
                    key: const Key('recoverable-amount'),
                    controller: _recoverable,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(labelText: 'Owed back'),
                    onChanged: (_) => setState(() {}),
                    validator: (v) {
                      final error = _amountError(v);
                      if (error != null) return error;
                      return MoneyCodec.parseMinorUnits(v!) > _parsedAmount
                          ? 'Cannot exceed the total paid.'
                          : null;
                    },
                  ),
                ],
                if (_kind == MovementKind.expense ||
                    _kind == MovementKind.refund ||
                    _kind == MovementKind.recoverable) ...[
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    key: const Key('entry-category'),
                    initialValue: _category,
                    isExpanded: true,
                    itemHeight: null,
                    selectedItemBuilder: (context) => [
                      const Text(
                        'Uncategorized',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      for (final c in categories)
                        Text(
                          c.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                    validator: (v) => _kind == MovementKind.refund && v == null
                        ? 'Choose the refunded category.'
                        : null,
                    decoration: const InputDecoration(labelText: 'Category'),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Uncategorized'),
                      ),
                      for (final c in categories)
                        DropdownMenuItem(value: c.id, child: Text(c.name)),
                    ],
                    onChanged: (v) => setState(() => _category = v),
                  ),
                ],
                if (_isSettlement && _person != null) ...[
                  const SizedBox(height: 16),
                  Surface(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Expanded(child: Text('Payment allocation')),
                            TextButton(
                              onPressed: _editAllocations,
                              child: const Text('Edit'),
                            ),
                          ],
                        ),
                        if (_allocations.isEmpty)
                          Text(
                            _parsedAmount <= BigInt.zero
                                ? 'Enter an amount to preview the split.'
                                : 'No eligible debt selected.',
                          ),
                        for (final a in _allocations)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Text(
                              '${widget.controller.state.obligations[a.obligationId]!.createdDate}  ·  ${_format(a.amountMinor)}',
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                TextFormField(
                  controller: _note,
                  maxLength: 2000,
                  decoration: const InputDecoration(
                    labelText: 'Note (optional)',
                  ),
                  textCapitalization: TextCapitalization.sentences,
                ),
                const SizedBox(height: 8),
                _DateField(
                  date: _date,
                  onChanged: (v) => setState(() => _date = v),
                ),
                if (_isLoan || _kind == MovementKind.recoverable)
                  Row(
                    children: [
                      Expanded(
                        child: TextButton.icon(
                          key: const Key('loan-due-date'),
                          icon: const Icon(Icons.event_outlined, size: 18),
                          label: Text(
                            _dueDate == null
                                ? 'Add due date (optional)'
                                : 'Due · $_dueDate',
                          ),
                          onPressed: _busy
                              ? null
                              : () async {
                                  final selected = await showDatePicker(
                                    context: context,
                                    initialDate: _dueDate == null
                                        ? DateTime.now()
                                        : DateTime.parse(_dueDate!),
                                    firstDate: DateTime(1900),
                                    lastDate: DateTime(2100, 12, 31),
                                  );
                                  if (selected != null && mounted) {
                                    setState(
                                      () => _dueDate = selected
                                          .toIso8601String()
                                          .substring(0, 10),
                                    );
                                  }
                                },
                        ),
                      ),
                      if (_dueDate != null)
                        IconButton(
                          tooltip: 'Remove due date',
                          onPressed: _busy
                              ? null
                              : () => setState(() => _dueDate = null),
                          icon: const Icon(Icons.close_rounded),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          if (_error != null) _ErrorText(_error!),
          const SizedBox(height: 14),
          SaveButton(busy: _busy, label: 'Review entry', onPressed: _review),
        ],
      );
    },
  );
}

class _DateField extends StatelessWidget {
  const _DateField({required this.date, required this.onChanged});
  final String date;
  final ValueChanged<String> onChanged;
  @override
  Widget build(BuildContext context) => TextButton.icon(
    icon: const Icon(Icons.calendar_today_outlined, size: 18),
    label: Text(friendlyDate(context, date)),
    onPressed: () async {
      final selected = await showDatePicker(
        context: context,
        initialDate: DateTime.parse(date),
        firstDate: DateTime(1900),
        lastDate: DateTime.now(),
      );
      if (selected != null) {
        onChanged(selected.toIso8601String().substring(0, 10));
      }
    },
  );
}

String? _amountError(
  String? value, {
  bool allowZero = false,
  bool allowNegative = false,
}) {
  try {
    MoneyCodec.parseMinorUnits(
      value ?? '',
      allowZero: allowZero,
      allowNegative: allowNegative,
    );
    return null;
  } on MoneyParseException catch (e) {
    return e.message;
  }
}

String _message(Object error) => failureText(error);

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Semantics(
      liveRegion: true,
      child: Text(
        message,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    ),
  );
}
