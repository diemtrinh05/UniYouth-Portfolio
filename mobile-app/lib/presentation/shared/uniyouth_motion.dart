import 'package:flutter/material.dart';

class UniYouthMotion {
  const UniYouthMotion._();

  static const feedback = Duration(milliseconds: 140);
  static const component = Duration(milliseconds: 220);
  static const page = Duration(milliseconds: 300);
  static const exit = Duration(milliseconds: 240);
  static const outcome = Duration(milliseconds: 430);
  static const enterCurve = Curves.easeOutCubic;

  static Duration respect(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

class UniYouthPageTransitions extends PageTransitionsBuilder {
  const UniYouthPageTransitions();

  @override
  Duration get transitionDuration => UniYouthMotion.page;

  @override
  Duration get reverseTransitionDuration => UniYouthMotion.exit;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final incoming = animation.drive(
      CurveTween(curve: UniYouthMotion.enterCurve),
    );
    return SlideTransition(
      position: incoming.drive(
        Tween(begin: const Offset(.055, 0), end: Offset.zero),
      ),
      textDirection: Directionality.of(context),
      child: FadeTransition(
        opacity: incoming.drive(Tween(begin: .35, end: 1)),
        child: ScaleTransition(
          scale: secondaryAnimation.drive(Tween(begin: 1, end: .985)),
          child: child,
        ),
      ),
    );
  }
}

/// Plays once when the real state is inserted or its keyed outcome changes.
class OutcomeMark extends StatelessWidget {
  const OutcomeMark({
    super.key,
    required this.icon,
    required this.foreground,
    required this.background,
    this.size = 52,
  });

  final IconData icon;
  final Color foreground;
  final Color background;
  final double size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: UniYouthMotion.respect(context, UniYouthMotion.outcome),
    tween: Tween(begin: 0, end: 1),
    curve: UniYouthMotion.enterCurve,
    builder: (context, value, child) => Transform.scale(
      scale: .76 + .24 * value,
      child: Opacity(opacity: value, child: child),
    ),
    child: SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(size * .32),
        ),
        child: Icon(icon, color: foreground, size: size * .5),
      ),
    ),
  );
}
