import 'ledger_engine.dart';
import 'models.dart';

class SpendingComparison {
  const SpendingComparison(this.current, this.previous, this.days);
  final BigInt current, previous;
  final int days;
}

/// Compare equal calendar-day windows only when both periods contain at least
/// three actual spending/refund records spread across two recorded dates.
SpendingComparison? spendingComparison(
  LedgerState state,
  String month,
  DateTime now,
) {
  final start = DateTime.parse('$month-01');
  if (start.isAfter(DateTime(now.year, now.month, 1))) return null;
  final before = DateTime(start.year, start.month - 1, 1);
  final currentDays = DateTime(start.year, start.month + 1, 0).day;
  final previousDays = DateTime(before.year, before.month + 1, 0).day;
  final days = start.year == now.year && start.month == now.month
      ? (now.day < previousDays ? now.day : previousDays)
      : (currentDays < previousDays ? currentDays : previousDays);
  List<LedgerEntry> window(DateTime first) => state.entries.where((e) {
    if (e.isReversed ||
        !{
          LedgerEntryKind.expense,
          LedgerEntryKind.recoverableExpense,
          LedgerEntryKind.billPayment,
          LedgerEntryKind.refund,
        }.contains(e.kind)) {
      return false;
    }
    final date = DateTime.parse(e.effectiveDate);
    return date.year == first.year &&
        date.month == first.month &&
        date.day <= days;
  }).toList();
  final current = window(start), previous = window(before);
  bool enough(List<LedgerEntry> rows) =>
      rows.length >= 3 && rows.map((e) => e.effectiveDate).toSet().length >= 2;
  if (!enough(current) || !enough(previous)) return null;
  BigInt total(List<LedgerEntry> rows) => rows.fold(
    BigInt.zero,
    (sum, e) =>
        sum +
        (e.kind == LedgerEntryKind.refund
            ? -e.amountMinor
            : e.ownCostMinor ?? e.amountMinor),
  );
  return SpendingComparison(total(current), total(previous), days);
}
