import 'package:material_ui/material_ui.dart';

import 'design.dart';

/// Full, exact text with optional line-break opportunities at grouping marks.
/// No count-up, rounding, ellipsis or fabricated intermediate money values.
class BalanceValue extends StatelessWidget {
  const BalanceValue(this.value, {super.key, this.size = 36, this.color});
  final String value;
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final style = TextStyle(
        fontFamily: 'Bricolage',
        fontSize: size,
        fontWeight: FontWeight.w800,
        letterSpacing: -1,
        height: 1.12,
        color: color,
      );
      final measure = TextPainter(
        text: TextSpan(text: value, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final needsBreaks =
          constraints.hasBoundedWidth && measure.width > constraints.maxWidth;
      measure.dispose();
      return Semantics(
        label: value,
        child: ExcludeSemantics(
          child: Text(
            needsBreaks ? value.replaceAll(',', ',\u200b') : value,
            style: style,
          ),
        ),
      );
    },
  );
}

class MoneyHero extends StatelessWidget {
  const MoneyHero({
    super.key,
    required this.label,
    required this.value,
    required this.secondaryLabel,
    required this.secondaryValue,
  });
  final String label, value, secondaryLabel, secondaryValue;
  @override
  Widget build(BuildContext context) => HisaabArrival(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(32),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF5530CA), Color(0xFF8059EF)],
          ),
        ),
        child: CustomPaint(
          painter: _OrbitPainter(),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: const TextStyle(
                          color: Color(0xFFE7DCFF),
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (MediaQuery.textScalerOf(context).scale(14) <= 20)
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .16),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.account_balance_wallet_outlined,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                BalanceValue(
                  value,
                  size: MediaQuery.textScalerOf(context).scale(14) > 20
                      ? 30
                      : 42,
                  color: Colors.white,
                ),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF4521AD).withValues(alpha: .65),
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: .12),
                    ),
                  ),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        secondaryLabel,
                        style: const TextStyle(
                          color: Color(0xFFE2D5FF),
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        secondaryValue,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _OrbitPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = Colors.white.withValues(alpha: .10);
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(
        Offset(size.width + 12, size.height * .60),
        68 + i * 27,
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_OrbitPainter oldDelegate) => false;
}

class QuickMove extends StatelessWidget {
  const QuickMove({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => HisaabPress(
    child: Material(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(
          color: Theme.of(context).colorScheme.outlineVariant
              .withValues(alpha: .6),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                child: Icon(icon, color: HisaabColors.ink, size: 23),
              ),
              const SizedBox(height: 9),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class WalletCard extends StatelessWidget {
  const WalletCard({
    super.key,
    required this.name,
    required this.kind,
    required this.value,
    required this.icon,
    required this.color,
    required this.onTap,
  });
  final String name, kind, value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => HisaabPress(
    child: Material(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(25),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Icon(icon, color: HisaabColors.ink, size: 25),
              ),
              const SizedBox(width: 15),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 3),
                    Text(kind, style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 12),
                    BalanceValue(value, size: 25),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Icon(Icons.arrow_outward_rounded, size: 19),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
