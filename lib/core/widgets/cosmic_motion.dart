import 'package:material_ui/material_ui.dart';

/// Returns `true` when executing inside Flutter's widget test binding
/// (`TestWidgetsFlutterBinding` and its subclasses).
bool get isRunningInFlutterTest =>
    WidgetsBinding.instance.runtimeType.toString().contains('Test');

/// Determines whether repeating ambient cosmic animations (such as star
/// twinkle or header mascot float) should run for [context].
///
/// Defaults to `false` inside `TestWidgetsFlutterBinding` so `pumpAndSettle()`
/// settles immediately across widget tests, while real Android/iOS builds
/// enable full ambient motion unless reduced motion or [TickerMode] disables
/// it. Pass [enableAmbientMotion] to explicitly override the default.
bool shouldRunCosmicAmbientMotion(
  BuildContext context, {
  bool? enableAmbientMotion,
}) {
  if (!TickerMode.valuesOf(context).enabled) {
    return false;
  }
  final bool disableAnimations =
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  if (disableAnimations) {
    return false;
  }
  return enableAmbientMotion ?? !isRunningInFlutterTest;
}

/// Finite staggered card entrance (`320ms` + `45ms` per index, capped at 6
/// items) that gently fades (`0.0 -> 1.0`) and slides (`Offset(0, 14) -> 0`)
/// cards in on mount using pure Flutter [TweenAnimationBuilder].
class CosmicEntrance extends StatelessWidget {
  const CosmicEntrance({
    super.key,
    required this.child,
    this.index = 0,
    this.slideOffsetY = 14.0,
  });

  final Widget child;
  final int index;
  final double slideOffsetY;

  static const int _baseDurationMs = 320;
  static const int _staggerStepMs = 45;
  static const int _maxStaggerIndex = 5; // 6 items: indices 0..5

  @override
  Widget build(BuildContext context) {
    final int clampedIndex = index.clamp(0, _maxStaggerIndex);
    final int delayMs = clampedIndex * _staggerStepMs;
    final int totalMs = _baseDurationMs + delayMs;
    final double startFraction = delayMs / totalMs;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: Duration(milliseconds: totalMs),
      curve: Interval(
        startFraction,
        1.0,
        curve: Curves.easeOutCubic,
      ),
      child: child,
      builder: (BuildContext context, double value, Widget? animatedChild) {
        final double clampedOpacity = value.clamp(0.0, 1.0);
        return Opacity(
          opacity: clampedOpacity,
          child: Transform.translate(
            offset: Offset(0, slideOffsetY * (1.0 - value)),
            child: animatedChild,
          ),
        );
      },
    );
  }
}

/// Finite `340ms` spring pop-in (`Curves.easeOutBack`, scale `0.92 -> 1.0` +
/// fade) for Cosmic Purple modal and bottom-sheet surfaces.
class CosmicModalEntrance extends StatelessWidget {
  const CosmicModalEntrance({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 340),
    this.initialScale = 0.92,
  });

  final Widget child;
  final Duration duration;
  final double initialScale;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: duration,
      curve: Curves.easeOutBack,
      child: child,
      builder: (BuildContext context, double value, Widget? animatedChild) {
        final double scale = initialScale + ((1.0 - initialScale) * value);
        final double opacity = (value / 0.65).clamp(0.0, 1.0);
        return Opacity(
          opacity: opacity,
          child: Transform.scale(
            scale: scale,
            alignment: Alignment.center,
            child: animatedChild,
          ),
        );
      },
    );
  }
}
