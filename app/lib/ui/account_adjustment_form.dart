part of 'forms.dart';

Future<void> accountAdjustmentForm(
  BuildContext context,
  FinanceController controller,
  String accountId, {
  required bool valuation,
}) {
  final account = controller.state.accounts[accountId];
  if (account == null) {
    showFailure(
      context,
      const DomainValidationException(
        'account_not_found',
        'This account is no longer available. Check Sync & review.',
      ),
    );
    return Future<void>.value();
  }
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    builder: (_) => _AccountAdjustmentForm(controller, account, valuation),
  );
}

class _AccountAdjustmentForm extends StatefulWidget {
  const _AccountAdjustmentForm(this.controller, this.account, this.valuation);
  final FinanceController controller;
  final Account account;
  String get accountId => account.id;
  final bool valuation;
  @override
  State<_AccountAdjustmentForm> createState() => _AccountAdjustmentFormState();
}

class _AccountAdjustmentFormState extends State<_AccountAdjustmentForm> {
  late final String _currency;
  final _operationId = FinanceController.newId();
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String _date = FinanceController.today();
  bool _busy = false;
  String? _error;
  FinanceController get c => widget.controller;
  Account get account => c.state.accounts[widget.accountId] ?? widget.account;
  bool get _available => c.state.accounts[widget.accountId]?.archived == false;
  String get heading =>
      widget.valuation ? 'Update investment value' : 'Correct balance';
  @override
  void initState() {
    super.initState();
    _currency = c.state.currencyCode;
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_available) return;
    if (!_form.currentState!.validate()) return;
    final reviewed = account;
    final amount = MoneyCodec.parseMinorUnits(
      _amount.text,
      allowZero: true,
      allowNegative: !widget.valuation && reviewed.kind == AccountKind.bank,
    );
    final spec = CurrencySpec.byCode(_currency);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(heading),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(reviewed.name),
              const SizedBox(height: 12),
              Text(
                'Recorded · ${MoneyCodec.format(reviewed.balanceMinor, spec: spec)}',
              ),
              Text('New total · ${MoneyCodec.format(amount, spec: spec)}'),
              Text(
                'Change · ${MoneyCodec.format(amount - reviewed.balanceMinor, spec: spec, showPlus: true)}',
              ),
              Text('Date · ${friendlyDate(context, _date)}'),
              const SizedBox(height: 12),
              Text(
                widget.valuation
                    ? 'No money moves between accounts. This records a total value, not an investment return.'
                    : 'This adjustment stays in history. It is not income or spending.',
              ),
              if (_note.text.trim().isNotEmpty) Text(_note.text.trim()),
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
            child: const Text('Confirm'),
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
      if (widget.valuation) {
        await c.updateInvestment(
          currencyCode: _currency,
          operationId: _operationId,
          accountId: reviewed.id,
          expectedRevision: reviewed.revision,
          value: amount,
          date: _date,
          note: _note.text.trim(),
        );
      } else {
        await c.correctBalance(
          currencyCode: _currency,
          operationId: _operationId,
          accountId: reviewed.id,
          expectedRevision: reviewed.revision,
          value: amount,
          date: _date,
          explanation: _note.text.trim(),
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
    builder: (context, _) => _FormLayout(
      title: heading,
      dirty: () => _amount.text.isNotEmpty || _note.text.isNotEmpty,
      busy: _busy,
      children: [
        Text(account.name, style: Theme.of(context).textTheme.titleMedium),
        Text('Recorded · ${money(c, account.balanceMinor)}'),
        const SizedBox(height: 20),
        Form(
          key: _form,
          child: Column(
            children: [
              TextFormField(
                key: const Key('adjustment-value'),
                controller: _amount,
                keyboardType: TextInputType.numberWithOptions(
                  decimal: true,
                  signed: !widget.valuation && account.kind == AccountKind.bank,
                ),
                decoration: InputDecoration(
                  labelText: widget.valuation
                      ? 'Current total value'
                      : 'Actual balance',
                  prefixText: '$_currency ',
                ),
                validator: (v) => _amountError(
                  v,
                  allowZero: true,
                  allowNegative:
                      !widget.valuation && account.kind == AccountKind.bank,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('adjustment-note'),
                controller: _note,
                maxLength: 240,
                decoration: InputDecoration(
                  labelText: widget.valuation
                      ? 'Note (optional)'
                      : 'Why does the balance differ?',
                  counterText: '',
                ),
                validator: (v) => !widget.valuation && (v ?? '').trim().isEmpty
                    ? 'Add an explanation for your history.'
                    : null,
              ),
              _DateField(
                date: _date,
                onChanged: (v) => setState(() => _date = v),
              ),
            ],
          ),
        ),
        if (_error != null) _ErrorText(_error!),
        if (!_available)
          const _ErrorText(
            'This account is unavailable or archived. Your draft is here. Close this form and check Sync & review.',
          ),
        const SizedBox(height: 16),
        SaveButton(
          busy: _busy,
          enabled: _available,
          label: 'Review change',
          onPressed: _save,
        ),
      ],
    ),
  );
}
