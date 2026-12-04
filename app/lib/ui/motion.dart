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
    if (Theme.of(context).platform == TargetPlatform.android) {
      return const FadeForwardsPageTransitionsBuilder().buildTransitions(
        route,
        context,
        animation,
        secondaryAnimation,
        child,
      );
    }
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
  const HisaabArrival({
    super.key,
    required this.child,
    this.milliseconds = 440,
  });
  final Widget child;
  final int milliseconds;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: HisaabMotion.duration(context, milliseconds),
    curve: Curves.easeOutCubic,
    child: child,
    builder: (context, value, child) => Transform.translate(
      offset: Offset(0, 20 * (1 - value)),
      child: Opacity(opacity: .35 + .65 * value, child: child),
    ),
  );
}

/// Tactile press feedback without owning the child's tap/semantics or delaying
/// its action. Reduced motion retains the normal Material ink response.
class HisaabPress extends StatefulWidget {
  const HisaabPress({super.key, required this.child});
  final Widget child;
  @override
  State<HisaabPress> createState() => _HisaabPressState();
}

class _HisaabPressState extends State<HisaabPress> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => setState(() => _down = true),
    onPointerUp: (_) => setState(() => _down = false),
    onPointerCancel: (_) => setState(() => _down = false),
    child: AnimatedScale(
      scale: _down && !MediaQuery.disableAnimationsOf(context) ? .965 : 1,
      duration: HisaabMotion.duration(context, _down ? 95 : 230),
      curve: Curves.easeOutCubic,
      child: widget.child,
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
