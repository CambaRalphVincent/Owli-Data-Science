import 'package:material_ui/material_ui.dart';

/// Returns `true` when executing inside Flutter's widget test binding
/// (`TestWidgetsFlutterBinding` and its subclasses).
bool get isRunningInFlutterTest =>
    WidgetsBinding.instance.runtimeType.toString().contains('Test');

final Stopwatch _cosmicAmbientClock = Stopwatch()..start();

/// Returns a continuous normalized `[0.0, 1.0)` phase for an ambient loop of
/// [period], anchored to a shared monotonic clock so ambient animations across
/// different tabs (such as header Owli mascots, orbital rings, and sky
/// starfields) remain seamlessly in phase when switching pages.
double cosmicAmbientPhase(Duration period) {
  final int periodMicros = period.inMicroseconds;
  if (periodMicros <= 0) return 0.0;
  return (_cosmicAmbientClock.elapsedMicroseconds % periodMicros) /
      periodMicros;
}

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

/// Provides active bottom-navigation tab transition [progress] (`0.0 -> 1.0`)
/// and [slideDirection] (`-1` or `+1`) from `AppShell` to descendant
/// [CosmicEntrance] widgets so cards cascade in with staggered horizontal
/// depth parallax rather than sliding as a rigid flat block.
class CosmicTabTransitionScope extends InheritedWidget {
  const CosmicTabTransitionScope({
    super.key,
    required this.progress,
    required this.slideDirection,
    required this.isIncoming,
    required super.child,
  });

  /// Curved tab transition progress (`0.0 -> 1.0`). When idle, `1.0`.
  final double progress;

  /// Horizontal slide direction (`+1` moving right, `-1` moving left).
  final int slideDirection;

  /// Whether this subtree is the incoming tab currently sliding into view.
  final bool isIncoming;

  static CosmicTabTransitionScope? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<CosmicTabTransitionScope>();
  }

  @override
  bool updateShouldNotify(covariant CosmicTabTransitionScope oldWidget) {
    return oldWidget.progress != progress ||
        oldWidget.slideDirection != slideDirection ||
        oldWidget.isIncoming != isIncoming;
  }
}

/// Finite staggered card entrance (`320ms` + `45ms` per index, capped at 6
/// items) that gently fades (`0.0 -> 1.0`) and slides (`Offset(0, 14) -> 0`)
/// cards in once on initial mount and stays settled across rebuilds and tab
/// switches, while layering subtle staggered horizontal follow-through
/// parallax when its parent tab slides in via [CosmicTabTransitionScope].
class CosmicEntrance extends StatefulWidget {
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
  static const double _tabParallaxStepX = 18.0;

  @override
  State<CosmicEntrance> createState() => _CosmicEntranceState();
}

class _CosmicEntranceState extends State<CosmicEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _animation;

  @override
  void initState() {
    super.initState();
    final int clampedIndex =
        widget.index.clamp(0, CosmicEntrance._maxStaggerIndex);
    final int delayMs = clampedIndex * CosmicEntrance._staggerStepMs;
    final int totalMs = CosmicEntrance._baseDurationMs + delayMs;
    final double startFraction = delayMs / totalMs;

    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: totalMs),
    );
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        startFraction,
        1.0,
        curve: Curves.easeOutCubic,
      ),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _animation.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final CosmicTabTransitionScope? tabScope =
        CosmicTabTransitionScope.maybeOf(context);
    final int clampedIndex =
        widget.index.clamp(0, CosmicEntrance._maxStaggerIndex);
    final double parallaxDx = (tabScope != null && tabScope.isIncoming)
        ? tabScope.slideDirection *
              (clampedIndex * CosmicEntrance._tabParallaxStepX) *
              (1.0 - tabScope.progress.clamp(0.0, 1.0))
        : 0.0;

    return AnimatedBuilder(
      animation: _animation,
      child: widget.child,
      builder: (BuildContext context, Widget? animatedChild) {
        final double value = _animation.value;
        final double clampedOpacity = value.clamp(0.0, 1.0);
        return Opacity(
          opacity: clampedOpacity,
          child: Transform.translate(
            offset: Offset(parallaxDx, widget.slideOffsetY * (1.0 - value)),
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
