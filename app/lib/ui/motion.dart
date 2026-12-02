import 'package:material_ui/material_ui.dart';

/// Short, finite motion. Financial amounts are never animated through fake values.
abstract final class HisaabMotion {
  static Duration duration(BuildContext context, int milliseconds) =>
      MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : Duration(milliseconds: milliseconds);
}

class HisaabPageTransitions extends PageTransitionsBuilder {
  const HisaabPageTransitions();
  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final eased = animation.drive(CurveTween(curve: Curves.easeOutCubic));
    return FadeTransition(
      opacity: eased,
      child: SlideTransition(
        position: eased.drive(
          Tween(begin: const Offset(.035, .015), end: Offset.zero),
        ),
        child: child,
      ),
    );
  }
}

/// One friendly arrival; it never loops or delays an action.
class HisaabArrival extends StatelessWidget {
  const HisaabArrival({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: HisaabMotion.duration(context, 360),
    curve: Curves.easeOutCubic,
    child: child,
    builder: (context, value, child) => Transform.translate(
      offset: Offset(0, 10 * (1 - value)),
      child: Opacity(opacity: .6 + .4 * value, child: child),
    ),
  );
}

/// Contextual identity icon; animation is reserved for confirmed saves.
class HisaabEmblem extends StatelessWidget {
  const HisaabEmblem(
    this.icon, {
    super.key,
    this.size = 58,
    this.animate = false,
  });
  final IconData icon;
  final double size;
  final bool animate;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final iconView = SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.primaryContainer,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: size * .48, color: scheme.onPrimaryContainer),
      ),
    );
    return ExcludeSemantics(
      child: !animate
          ? iconView
          : TweenAnimationBuilder<double>(
              tween: Tween(begin: .85, end: 1),
              duration: HisaabMotion.duration(context, 200),
              curve: Curves.easeOutCubic,
              child: iconView,
              builder: (context, value, child) =>
                  Transform.scale(scale: value, child: child),
            ),
    );
  }
}

class HisaabProgress extends StatelessWidget {
  const HisaabProgress({
    super.key,
    required this.value,
    required this.label,
    this.color,
    this.height = 8,
  });
  final double value, height;
  final String label;
  final Color? color;
  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    value: '${(value * 100).round()}%',
    child: ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value),
        duration: HisaabMotion.duration(context, 460),
        curve: Curves.easeOutCubic,
        builder: (context, progress, _) => LinearProgressIndicator(
          value: progress,
          minHeight: height,
          color: color,
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    ),
  );
}
