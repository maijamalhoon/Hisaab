part of 'forms.dart';

Future<void> billForm(
  BuildContext context,
  FinanceController controller, {
  String? billId,
  LedgerEntry? correction,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  isDismissible: false,
  enableDrag: false,
  builder: (_) =>
      _ObligationForm(controller, billId: billId, correction: correction),
);

Future<void> openingDebtForm(
  BuildContext context,
  FinanceController controller,
  String personId,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  isDismissible: false,
  enableDrag: false,
  builder: (_) => _ObligationForm(controller, personId: personId),
);

/// Creation and payment use separate validated commands, with a shared draft
/// layout and review. No money is written when opening or reviewing the form.
class _ObligationForm extends StatefulWidget {
  const _ObligationForm(
    this.controller, {
    this.billId,
    this.personId,
    this.correction,
  });
  final FinanceController controller;
  final String? billId, personId;
  final LedgerEntry? correction;
  @override
  State<_ObligationForm> createState() => _ObligationFormState();
}

class _ObligationFormState extends State<_ObligationForm> {
  late final String _currency;
  final _operationId = FinanceController.newId();
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _amount = TextEditingController();
  String _date = FinanceController.today();
  String? _dueDate, _category, _account;
  ObligationDirection _direction = ObligationDirection.receivable;
  bool _busy = false;
  String? _error;
  bool get _payment => widget.billId != null;
  bool get _opening => widget.personId != null;
  FinanceController get c => widget.controller;
  BigInt get _remaining =>
      (c.state.obligations[widget.billId]?.remainingMinor ?? BigInt.zero) +
      (widget.correction?.amountMinor ?? BigInt.zero);
  String? get _referenceError {
    if (_payment && !c.state.obligations.containsKey(widget.billId)) {
      return 'This bill is no longer available. Your draft is here. Close this form and check Sync & review.';
    }
    if (_opening && c.state.people[widget.personId]?.archived != false) {
      return 'This person is unavailable or archived. Your draft is here. Close this form and check Sync & review.';
    }
    return null;
  }

  String get _heading => widget.correction != null
      ? 'Correct bill payment'
      : _payment
      ? 'Record bill payment'
      : _opening
      ? 'Existing debt'
      : 'Add a bill';

  @override
  void initState() {
    super.initState();
    _currency = c.state.currencyCode;
    final original = widget.correction;
    if (original != null) {
      _amount.text = MoneyCodec.toDecimalString(original.amountMinor);
      _date = original.effectiveDate;
    }
    _account = c.state.accounts.values
        .where((a) => !a.archived)
        .firstOrNull
        ?.id;
    if (original?.accountId != null &&
        c.state.accounts[original!.accountId]?.archived == false) {
      _account = original.accountId;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_referenceError != null) {
      setState(() => _error = _referenceError);
      return;
    }
    if (!_form.currentState!.validate()) return;
    final amount = MoneyCodec.parseMinorUnits(_amount.text);
    final reviewedState = c.state;
    final accountId = _account;
    final categoryId = _category;
    final remaining = _remaining;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_heading),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                MoneyCodec.format(amount, spec: CurrencySpec.byCode(_currency)),
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 16),
              Text(
                _payment
                    ? reviewedState.obligations[widget.billId]!.title
                    : _opening
                    ? reviewedState.people[widget.personId]!.name
                    : _title.text.trim(),
              ),
              if (_opening)
                Text(
                  _direction == ObligationDirection.receivable
                      ? 'They owe you'
                      : 'You owe them',
                ),
              if (_payment) ...[
                Text('From · ${reviewedState.accounts[accountId]!.name}'),
                Text(
                  'Remaining · ${MoneyCodec.format(remaining - amount, spec: CurrencySpec.byCode(_currency))}',
                ),
              ],
              Text('Date · ${friendlyDate(context, _date)}'),
              if (!_payment && _dueDate != null) Text('Due · $_dueDate'),
              const SizedBox(height: 12),
              Text(
                _payment
                    ? 'Records money you already paid. This does not send a payment.'
                    : _opening
                    ? 'Your account balances stay unchanged.'
                    : 'No money leaves your accounts yet. Spending counts as you pay.',
              ),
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
            child: const Text('Record'),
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
      if (_payment) {
        await c.payBill(
          currencyCode: _currency,
          operationId: _operationId,
          billId: widget.billId!,
          correctionEntryId: widget.correction?.id,
          accountId: accountId!,
          amount: amount,
          date: _date,
        );
      } else if (_opening) {
        await c.addOpeningDebt(
          currencyCode: _currency,
          operationId: _operationId,
          personId: widget.personId!,
          direction: _direction,
          amount: amount,
          date: _date,
          dueDate: _dueDate,
          note: _title.text.trim(),
        );
      } else {
        await c.addBill(
          currencyCode: _currency,
          operationId: _operationId,
          title: _title.text.trim(),
          amount: amount,
          date: _date,
          dueDate: _dueDate,
          categoryId: categoryId,
        );
      }
      unawaited(touchFeedback(enabled: c.hapticsEnabled, saved: true));
      if (mounted) {
        showSaved(context);
        Navigator.pop(context);
      }
    } catch (error) {
      if (mounted) setState(() => _error = _message(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) {
      if (_account != null && c.state.accounts[_account]?.archived != false) {
        _account = null;
        _error = 'A selected account changed. Choose again before saving.';
      }
      if (_category != null &&
          c.state.categories[_category]?.archived != false) {
        _category = null;
        _error = 'A selected category changed. Choose again before saving.';
      }
      return _FormLayout(
        title: _heading,
        busy: _busy,
        dirty: () =>
            _amount.text.isNotEmpty ||
            _title.text.isNotEmpty ||
            _dueDate != null,
        children: [
          if (_payment) ...[
            Text(
              c.state.obligations[widget.billId]?.title ?? 'Bill unavailable',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (_referenceError == null)
              Text('${money(c, _remaining)} remaining'),
            const SizedBox(height: 16),
          ],
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!_payment) ...[
                  if (_opening) ...[
                    DropdownButtonFormField<ObligationDirection>(
                      isExpanded: true,
                      initialValue: _direction,
                      decoration: const InputDecoration(
                        labelText: 'Who owes whom?',
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: ObligationDirection.receivable,
                          child: Text('They owe me'),
                        ),
                        DropdownMenuItem(
                          value: ObligationDirection.payable,
                          child: Text('I owe them'),
                        ),
                      ],
                      onChanged: _busy
                          ? null
                          : (v) => setState(() => _direction = v!),
                    ),
                    const SizedBox(height: 14),
                  ],
                  TextFormField(
                    key: const Key('obligation-title'),
                    controller: _title,
                    maxLength: 120,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      labelText: _opening ? 'Note (optional)' : 'Bill name',
                      counterText: '',
                    ),
                    validator: (v) => !_opening && (v ?? '').trim().isEmpty
                        ? 'Give this bill a name.'
                        : null,
                  ),
                  const SizedBox(height: 14),
                ],
                TextFormField(
                  key: const Key('obligation-amount'),
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: _payment ? 'Amount paid' : 'Amount',
                    prefixText: '$_currency ',
                  ),
                  validator: (v) {
                    final error = _amountError(v);
                    if (error != null) return error;
                    return _payment &&
                            MoneyCodec.parseMinorUnits(v!) > _remaining
                        ? 'More than the remaining bill. Check the amount.'
                        : null;
                  },
                ),
                const SizedBox(height: 14),
                if (_payment)
                  DropdownButtonFormField<String>(
                    initialValue: _account,
                    decoration: const InputDecoration(labelText: 'Paid from'),
                    isExpanded: true,
                    items: [
                      for (final a in c.state.accounts.values.where(
                        (a) => !a.archived,
                      ))
                        DropdownMenuItem(value: a.id, child: Text(a.name)),
                    ],
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _account = v),
                    validator: (v) =>
                        v == null ? 'Add an account in Money first.' : null,
                  ),
                if (!_payment && !_opening)
                  DropdownButtonFormField<String>(
                    initialValue: _category,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Spending category',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: null,
                        child: Text('Uncategorized'),
                      ),
                      for (final category in c.state.categories.values.where(
                        (cat) => !cat.archived,
                      ))
                        DropdownMenuItem(
                          value: category.id,
                          child: Text(category.name),
                        ),
                    ],
                    onChanged: _busy
                        ? null
                        : (v) => setState(() => _category = v),
                  ),
                const SizedBox(height: 8),
                _DateField(
                  date: _date,
                  onChanged: (v) => setState(() => _date = v),
                ),
                if (!_payment)
                  TextButton.icon(
                    icon: const Icon(Icons.event_outlined),
                    label: Text(
                      _dueDate == null
                          ? 'Add due date (optional)'
                          : 'Due · $_dueDate',
                    ),
                    onPressed: _busy
                        ? null
                        : () async {
                            final date = await showDatePicker(
                              context: context,
                              initialDate: DateTime.parse(_dueDate ?? _date),
                              firstDate: DateTime(1900),
                              lastDate: DateTime(2100, 12, 31),
                            );
                            if (date != null && mounted) {
                              setState(
                                () => _dueDate = date
                                    .toIso8601String()
                                    .substring(0, 10),
                              );
                            }
                          },
                  ),
                if (_dueDate != null && !_payment)
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _dueDate = null),
                    child: const Text('Remove due date'),
                  ),
              ],
            ),
          ),
          if (_error != null) _ErrorText(_error!),
          if (_referenceError != null) _ErrorText(_referenceError!),
          const SizedBox(height: 16),
          SaveButton(
            busy: _busy,
            enabled: _referenceError == null,
            label: 'Review entry',
            onPressed: _save,
          ),
        ],
      );
    },
  );
}
