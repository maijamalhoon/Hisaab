part of 'forms.dart';

Future<void> writeOffForm(
  BuildContext context,
  FinanceController controller,
  Obligation obligation,
) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  isDismissible: false,
  enableDrag: false,
  builder: (_) => _WriteOffForm(controller, obligation),
);

class _WriteOffForm extends StatefulWidget {
  const _WriteOffForm(this.controller, this.obligation);
  final FinanceController controller;
  final Obligation obligation;
  @override
  State<_WriteOffForm> createState() => _WriteOffFormState();
}

class _WriteOffFormState extends State<_WriteOffForm> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  final _operationId = FinanceController.newId();
  late Obligation _original;
  late final String _currency;
  String _date = FinanceController.today();
  String? _error;
  bool _busy = false, _reviewing = false, _stale = false;
  FinanceController get c => widget.controller;
  bool get _available =>
      c.state.obligations[_original.id]?.isClosed == false &&
      (_original.personId == null ||
          c.state.people[_original.personId]?.archived == false);
  String _format(BigInt value) =>
      MoneyCodec.format(value, spec: CurrencySpec.byCode(_currency));

  @override
  void initState() {
    super.initState();
    _original = widget.obligation;
    _currency = c.state.currencyCode;
  }

  @override
  void dispose() {
    _amount.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    if (!await confirmReloadDraft(context) || !mounted) return;
    final current = c.state.obligations[_original.id];
    if (current == null || current.isClosed) return;
    setState(() {
      _original = current;
      _amount.clear();
      _reason.clear();
      _date = FinanceController.today();
      _error = null;
      _stale = false;
    });
  }

  Future<void> _review() async {
    if (_busy || _reviewing || !_available || !_form.currentState!.validate()) {
      return;
    }
    final amount = MoneyCodec.parseMinorUnits(_amount.text);
    final original = _original;
    final date = _date;
    final reason = _reason.text.trim();
    setState(() => _reviewing = true);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Review write-off'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _format(amount),
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 12),
            Text(
              original.isBill
                  ? original.title
                  : c.state.people[original.personId]?.name ?? 'Debt',
            ),
            VisualFact(
              icon: Icons.handshake_outlined,
              label: 'Remaining',
              value: _format(original.remainingMinor - amount),
            ),
            Text('Date · ${friendlyDate(context, date)}'),
            const SizedBox(height: 12),
            VisualFact(
              icon: Icons.account_balance_wallet_outlined,
              label: 'Cash change',
              value: _format(BigInt.zero),
            ),
            VisualFact(
              icon: original.direction == ObligationDirection.receivable
                  ? Icons.south_east_rounded
                  : Icons.north_east_rounded,
              label: 'Net worth',
              value:
                  '${original.direction == ObligationDirection.receivable ? '−' : '+'}${_format(amount)}',
            ),
            const SizedBox(height: 12),
            Text(reason),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Edit'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Record write-off'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() => _reviewing = false);
    if (confirmed != true) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await c.writeOff(
        operationId: _operationId,
        obligationId: original.id,
        expectedRevision: original.revision,
        amount: amount,
        date: date,
        reason: reason,
        currencyCode: _currency,
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Write-off recorded')));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = _message(e);
          _stale = e is DomainValidationException && e.code == 'stale_edit';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: c,
    builder: (context, _) => _FormLayout(
      title: 'Write off a debt',
      dirty: () => _amount.text.isNotEmpty || _reason.text.isNotEmpty,
      busy: _busy || _reviewing,
      children: [
        Text('Recorded debt · ${_format(_original.remainingMinor)}'),
        const SizedBox(height: 20),
        Form(
          key: _form,
          child: Column(
            children: [
              TextFormField(
                key: const Key('write-off-amount'),
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Amount to write off',
                  prefixText: '$_currency ',
                ),
                validator: (v) {
                  final error = _amountError(v);
                  if (error != null) return error;
                  return MoneyCodec.parseMinorUnits(v!) >
                          _original.remainingMinor
                      ? 'More than the recorded debt.'
                      : null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('write-off-reason'),
                controller: _reason,
                maxLength: 240,
                decoration: const InputDecoration(labelText: 'Reason'),
                validator: (v) => (v ?? '').trim().isEmpty
                    ? 'Add a reason for the write-off.'
                    : null,
              ),
              _DateField(
                date: _date,
                onChanged: (v) => setState(() => _date = v),
              ),
            ],
          ),
        ),
        if (_error != null && _available) _ErrorText(_error!),
        if (!_available) const _ErrorText('Debt closed or unavailable'),
        if (_stale && _available)
          OutlinedButton(
            onPressed: _busy ? null : _reload,
            child: const Text('Review latest details'),
          ),
        const SizedBox(height: 16),
        SaveButton(
          busy: _busy,
          enabled: _available && !_reviewing,
          label: 'Review write-off',
          onPressed: _review,
        ),
      ],
    ),
  );
}
