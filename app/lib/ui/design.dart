import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'motion.dart';
import 'layout_tokens.dart';
export 'layout_tokens.dart';
import 'avatar_catalog.dart';
export 'motion.dart';

import '../application/finance_controller.dart';
import '../domain/models.dart';
import '../domain/ledger_engine.dart';
import '../domain/money.dart';

abstract final class HisaabColors {
  static const violet = Color(0xFF6842E8);
  static const mint = Color(0xFF99E2CE);
  static const green = Color(0xFF18755F);
  static const pink = Color(0xFFF4A8BE);
  static const rose = Color(0xFFB03355);
  static const mango = Color(0xFFFFCD72);
  static const ink = Color(0xFF28213D);
  static const cream = Color(0xFFF8F7FC);
}

class VisualFact extends StatelessWidget {
  const VisualFact({
    super.key,
    required this.icon,
    required this.label,
    this.value,
  });
  final IconData icon;
  final String label;
  final String? value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(child: Icon(icon, size: 22)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: value == null
                    ? null
                    : Theme.of(context).textTheme.bodySmall,
              ),
              if (value != null)
                Text(value!, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
        ),
      ],
    ),
  );
}

ThemeData hisaabTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final baseScheme = ColorScheme.fromSeed(
    seedColor: HisaabColors.violet,
    brightness: brightness,
    surface: dark ? const Color(0xFF161221) : HisaabColors.cream,
  );
  final scheme = baseScheme.copyWith(
    primary: dark ? const Color(0xFFC8B6FF) : HisaabColors.violet,
    surfaceContainerLow: dark ? const Color(0xFF211C30) : Colors.white,
    surfaceContainerHigh: dark
        ? const Color(0xFF30283F)
        : const Color(0xFFEFEBF8),
    outlineVariant: dark ? const Color(0xFF443A55) : const Color(0xFFE6E0F1),
    onSurface: dark ? const Color(0xFFF5F0FF) : HisaabColors.ink,
    primaryContainer: dark ? const Color(0xFF47327F) : const Color(0xFFECE5FF),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    pageTransitionsTheme: PageTransitionsTheme(
      builders: {
        ...const PageTransitionsTheme().builders,
        TargetPlatform.android: const HisaabPageTransitions(),
        TargetPlatform.windows: const HisaabPageTransitions(),
        TargetPlatform.linux: const HisaabPageTransitions(),
      },
    ),
    fontFamily: 'Bricolage',
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleSpacing: 20,
      toolbarHeight: 68,
      titleTextStyle: TextStyle(
        fontFamily: 'Bricolage',
        fontSize: 23,
        fontWeight: FontWeight.w700,
        letterSpacing: -.7,
        color: scheme.onSurface,
      ),
    ),
    textTheme: TextTheme(
      displaySmall: TextStyle(
        fontSize: 40,
        fontWeight: FontWeight.w800,
        letterSpacing: -1.7,
        color: scheme.onSurface,
      ),
      headlineMedium: TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.w700,
        letterSpacing: -1,
        color: scheme.onSurface,
      ),
      titleLarge: TextStyle(
        fontSize: 23,
        fontWeight: FontWeight.w700,
        letterSpacing: -.6,
        color: scheme.onSurface,
      ),
      titleMedium: TextStyle(
        fontSize: 17,
        fontWeight: FontWeight.w600,
        color: scheme.onSurface,
      ),
      bodyLarge: TextStyle(fontSize: 16, height: 1.4, color: scheme.onSurface),
      bodyMedium: TextStyle(fontSize: 14, height: 1.4, color: scheme.onSurface),
      bodySmall: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF282236) : const Color(0xFFF2EFF9),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(HisaabLayout.controlRadius),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(HisaabLayout.controlRadius),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(HisaabLayout.controlRadius),
        borderSide: BorderSide(color: scheme.primary, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 56),
        textStyle: const TextStyle(
          fontFamily: 'Bricolage',
          fontSize: 16,
          fontWeight: FontWeight.w700,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HisaabLayout.controlRadius),
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 54),
        side: BorderSide(color: scheme.outlineVariant, width: 1.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: const TextStyle(
          fontFamily: 'Bricolage',
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
          fontFamily: 'Bricolage',
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    chipTheme: ChipThemeData(
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      showCheckmark: false,
      backgroundColor: scheme.surfaceContainerHigh,
      selectedColor: scheme.primaryContainer,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      showDragHandle: true,
      modalBarrierColor: HisaabColors.ink.withValues(alpha: .38),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
    ),
  );
}

class Surface extends StatelessWidget {
  const Surface({
    super.key,
    required this.child,
    this.color,
    this.padding = const EdgeInsets.all(HisaabLayout.pageInset),
  });
  final Widget child;
  final Color? color;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => Material(
    color: color ?? Theme.of(context).colorScheme.surfaceContainerLow,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(HisaabLayout.cardRadius),
      side: BorderSide(
        color: color == null
            ? Theme.of(context).colorScheme.outlineVariant.withValues(alpha: .7)
            : Colors.transparent,
      ),
    ),
    child: SizedBox(
      width: double.infinity,
      child: Padding(padding: padding, child: child),
    ),
  );
}

String money(FinanceController controller, BigInt value) =>
    controller.hideAmounts
    ? '••••'
    : MoneyCodec.format(
        value,
        spec: CurrencySpec.byCode(controller.state.currencyCode),
      );

String kindLabel(AccountKind kind) => switch (kind) {
  AccountKind.bank => 'Bank',
  AccountKind.cash => 'Cash',
  AccountKind.savings => 'Savings',
  AccountKind.invest => 'Investment',
};
IconData accountIcon(AccountKind kind) => switch (kind) {
  AccountKind.bank => Icons.account_balance_outlined,
  AccountKind.cash => Icons.wallet_outlined,
  AccountKind.savings => Icons.savings_outlined,
  AccountKind.invest => Icons.trending_up_rounded,
};
Color accountColor(AccountKind kind) => switch (kind) {
  AccountKind.bank => const Color(0xFFD9D0FF),
  AccountKind.cash => HisaabColors.mango,
  AccountKind.savings => HisaabColors.mint,
  AccountKind.invest => HisaabColors.pink,
};

class PersonAvatar extends StatelessWidget {
  const PersonAvatar(this.person, {super.key, this.size = 48});
  final Person person;
  final double size;
  @override
  Widget build(BuildContext context) => AvatarPortrait(
    seed: person.avatarSeed,
    colorHex: person.avatarColorHex,
    photo: person.photoPath,
    size: size,
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 12),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 6,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        if (action != null)
          TextButton(onPressed: onAction, child: Text(action!)),
      ],
    ),
  );
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.action,
    required this.onAction,
  });
  final IconData icon;
  final String title, action;
  final VoidCallback onAction;
  @override
  Widget build(BuildContext context) => Surface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MoneyScene(icon: icon),
        const SizedBox(height: 12),
        Text(title, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 20),
        FilledButton(onPressed: onAction, child: Text(action)),
      ],
    ),
  );
}

class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 48});
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Hisaab',
    image: true,
    child: SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _MarkPainter()),
    ),
  );
}

class _MarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = HisaabColors.violet;
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Offset.zero & size,
        topLeft: Radius.circular(size.width * .36),
        topRight: Radius.circular(size.width * .36),
        bottomRight: Radius.circular(size.width * .36),
        bottomLeft: Radius.circular(size.width * .12),
      ),
      paint,
    );
    paint
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.width * .09
      ..strokeCap = StrokeCap.round;
    final w = size.width;
    canvas.drawLine(Offset(w * .3, w * .29), Offset(w * .3, w * .71), paint);
    canvas.drawLine(Offset(w * .7, w * .29), Offset(w * .7, w * .71), paint);
    canvas.drawLine(Offset(w * .3, w * .5), Offset(w * .7, w * .5), paint);
    paint
      ..style = PaintingStyle.fill
      ..color = HisaabColors.mango;
    canvas.drawCircle(Offset(w * .7, w * .28), w * .09, paint);
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) => false;
}

class HoldingsRing extends StatelessWidget {
  const HoldingsRing({
    super.key,
    required this.values,
    required this.colors,
    required this.label,
  });
  final List<BigInt> values;
  final List<Color> colors;
  final String label;
  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    image: true,
    child: SizedBox.square(
      dimension: 136,
      child: CustomPaint(
        painter: _RingPainter(values, colors),
        child: const Center(
          child: Icon(Icons.account_balance_wallet_outlined, size: 28),
        ),
      ),
    ),
  );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.values, this.colors);
  final List<BigInt> values;
  final List<Color> colors;
  @override
  void paint(Canvas canvas, Size size) {
    final total = values.fold(BigInt.zero, (a, b) => a + b);
    if (total <= BigInt.zero) return;
    final rect = (Offset.zero & size).deflate(13);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 17
      ..strokeCap = StrokeCap.butt;
    var angle = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      if (values[i] <= BigInt.zero) continue;
      final fraction =
          (values[i] * BigInt.from(1000000) ~/ total).toInt() / 1000000;
      final sweep = fraction * 2 * math.pi;
      paint.color = colors[i];
      canvas.drawArc(
        rect,
        angle + .015,
        math.max(0, sweep - .03),
        false,
        paint,
      );
      angle += sweep;
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => true;
}

String failureText(Object error) => switch (error) {
  DomainValidationException e => switch (e.code) {
    'stale_edit' => 'Details changed · Review latest',
    'currency_changed' => 'Currency changed · Reopen form',
    'currency_locked' => 'Currency locked',
    'currency_required' || 'unsupported_command' => 'Update Hisaab',
    'category_archived' => 'Category archived · Choose another',
    'account_archived' => 'Account archived',
    'person_archived' => 'Person archived',
    'account_not_found' => 'Account unavailable',
    'person_not_found' => 'Person unavailable',
    'category_not_found' => 'Category unavailable',
    'bill_not_found' => 'Bill unavailable',
    'obligation_not_found' => 'Debt unavailable',
    'entry_not_found' => 'Entry unavailable',
    'ambiguous_reversal' => 'Reverse later activity first',
    'correction_before_later_activity' ||
    'valuation_before_later_activity' => 'Check later activity',
    'date_before_account_opening' => 'Date precedes account opening',
    'payment_before_bill' => 'Date precedes bill',
    'write_off_before_debt' => 'Date precedes debt',
    'forgiveness_exceeds_remaining' ||
    'bill_payment_exceeds_remaining' ||
    'allocation_exceeds_remaining' => 'Exceeds remaining amount',
    'recoverable_exceeds_total' => 'Owed amount exceeds total',
    'invalid_photo' => 'Choose another photo',
    'insufficient_funds' => 'Insufficient balance',
    _ => e.message,
  },
  MoneyParseException e => e.message,
  _ => 'Save failed · Retry',
};

void showFailure(BuildContext context, Object error) {
  final message = failureText(error);
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

void showSaved(BuildContext context, [String message = 'Saved']) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        showCloseIcon: true,
        content: Row(
          children: [
            const HisaabEmblem(Icons.check_rounded, size: 30, animate: true),
            const SizedBox(width: 12),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
}

String friendlyDate(BuildContext context, String value) {
  final date = DateTime.tryParse(value);
  return date == null
      ? value
      : '${MaterialLocalizations.of(context).formatMediumDate(date)}, ${date.year}';
}

Future<bool> confirmReloadDraft(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Load latest details?'),
        content: const VisualFact(
          icon: Icons.edit_off_outlined,
          label: 'Replace unsaved edits',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep draft'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Load latest'),
          ),
        ],
      ),
    ) ==
    true;

/// Native vector artwork: no fictitious balances, trends or score.
class MoneyScene extends StatelessWidget {
  const MoneyScene({
    super.key,
    this.icon = Icons.wallet_outlined,
    this.height = 152,
  });
  final IconData icon;
  final double height;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: Center(
        child: SizedBox(
          width: 240,
          height: height,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 144,
                height: 144,
                decoration: const BoxDecoration(
                  color: Color(0xFFECE5FF),
                  shape: BoxShape.circle,
                ),
              ),
              Transform.rotate(
                angle: -.16,
                child: Container(
                  width: 112,
                  height: 88,
                  decoration: BoxDecoration(
                    color: HisaabColors.mint,
                    borderRadius: BorderRadius.circular(22),
                  ),
                  transform: Matrix4.translationValues(-24, -10, 0),
                ),
              ),
              Transform.rotate(
                angle: .10,
                child: Container(
                  width: 112,
                  height: 88,
                  decoration: BoxDecoration(
                    color: HisaabColors.violet,
                    borderRadius: BorderRadius.circular(22),
                    boxShadow: [
                      BoxShadow(
                        color: HisaabColors.violet.withValues(alpha: .18),
                        blurRadius: 18,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Icon(icon, color: Colors.white, size: 42),
                ),
              ),
              Positioned(
                right: 34,
                bottom: 14,
                child: Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: HisaabColors.mango,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 4),
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: HisaabColors.ink,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
