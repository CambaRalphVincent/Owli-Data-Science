import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'cosmic_motion.dart';

/// Deep cosmic indigo gradient wrapper (`#3B2378` -> `#2B1760`) accented with
/// subtle starlight dots, a pale lavender crescent moon, delicate
/// constellation lines, scroll-driven parallax depth, and (on real devices)
/// twinkling sparkles plus occasional diagonal shooting-star comet trails.
///
/// The painted sky layer is wrapped in [IgnorePointer] so touches pass cleanly
/// through to [child].
class CosmicBackground extends StatefulWidget {
  const CosmicBackground({
    super.key,
    required this.child,
    this.showMoon = true,
    this.showConstellations = true,
    this.enableAmbientMotion,
    this.scrollOffset = 0.0,
    this.horizontalParallax = 0.0,
  });

  final Widget child;
  final bool showMoon;
  final bool showConstellations;

  /// Optional override for ambient star twinkle and shooting stars. Defaults
  /// to `false` inside Flutter widget tests and `true` on real devices.
  final bool? enableAmbientMotion;

  /// Current vertical scroll offset in logical pixels. Drives a `0.25x`
  /// parallax drift on constellations, moon, nebula glow, and distant stars.
  final double scrollOffset;

  /// Optional horizontal sky shift in logical pixels (for example, driven by
  /// bottom-navigation tab transitions in `AppShell`).
  final double horizontalParallax;

  @override
  State<CosmicBackground> createState() => _CosmicBackgroundState();
}

class _CosmicBackgroundState extends State<CosmicBackground>
    with SingleTickerProviderStateMixin {
  static const Duration _ambientPeriod = Duration(milliseconds: 10800);

  AnimationController? _ambientController;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAmbientTicker();
  }

  @override
  void didUpdateWidget(covariant CosmicBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enableAmbientMotion != widget.enableAmbientMotion) {
      _syncAmbientTicker();
    }
  }

  void _syncAmbientTicker() {
    final bool shouldAnimate = shouldRunCosmicAmbientMotion(
      context,
      enableAmbientMotion: widget.enableAmbientMotion,
    );

    if (shouldAnimate) {
      // 10.8s cycle = 3 seamless 3.6s star-twinkle loops + 2 spaced comet sweeps.
      _ambientController ??= AnimationController(
        vsync: this,
        duration: _ambientPeriod,
      );
      if (!_ambientController!.isAnimating) {
        _ambientController!.value = cosmicAmbientPhase(_ambientPeriod);
        _ambientController!.repeat();
      }
    } else if (_ambientController != null) {
      _ambientController!.stop(canceled: false);
    }
  }

  @override
  void dispose() {
    _ambientController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: AppColors.cosmicGradient,
      ),
      child: Stack(
        fit: StackFit.passthrough,
        children: <Widget>[
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _CosmicSkyPainter(
                    showMoon: widget.showMoon,
                    showConstellations: widget.showConstellations,
                    ambient: _ambientController,
                    scrollOffset: widget.scrollOffset,
                    horizontalParallax: widget.horizontalParallax,
                  ),
                ),
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class _StarPoint {
  const _StarPoint(
    this.dx,
    this.dy,
    this.radius,
    this.alpha, {
    this.isSparkle = false,
  });

  /// Normalized horizontal coordinate (0.0 .. 1.0).
  final double dx;

  /// Normalized vertical coordinate (0.0 .. 1.0).
  final double dy;
  final double radius;
  final double alpha;
  final bool isSparkle;
}

class _CosmicSkyPainter extends CustomPainter {
  const _CosmicSkyPainter({
    required this.showMoon,
    required this.showConstellations,
    required this.scrollOffset,
    this.horizontalParallax = 0.0,
    this.ambient,
  }) : super(repaint: ambient);

  final bool showMoon;
  final bool showConstellations;
  final double scrollOffset;
  final double horizontalParallax;
  final Animation<double>? ambient;

  // Top-left zig-zag constellation nodes (matching mockups).
  static const List<Offset> _topConstellation = <Offset>[
    Offset(0.06, 0.075),
    Offset(0.14, 0.042),
    Offset(0.21, 0.062),
    Offset(0.29, 0.032),
  ];

  // Lower-left zig-zag constellation nodes (matching Home / Study mockups).
  static const List<Offset> _bottomConstellation = <Offset>[
    Offset(0.19, 0.825),
    Offset(0.26, 0.795),
    Offset(0.33, 0.812),
    Offset(0.40, 0.786),
  ];

  static const List<_StarPoint> _stars = <_StarPoint>[
    _StarPoint(0.36, 0.03, 1.4, 0.55),
    _StarPoint(0.53, 0.03, 2.2, 0.82, isSparkle: true),
    _StarPoint(0.64, 0.042, 1.2, 0.45),
    _StarPoint(0.45, 0.062, 2.4, 0.78, isSparkle: true),
    _StarPoint(0.74, 0.082, 2.0, 0.75, isSparkle: true),
    _StarPoint(0.96, 0.035, 1.3, 0.55),
    _StarPoint(0.03, 0.24, 1.9, 0.65, isSparkle: true),
    _StarPoint(0.96, 0.19, 2.1, 0.72, isSparkle: true),
    _StarPoint(0.97, 0.36, 1.2, 0.50),
    _StarPoint(0.03, 0.51, 1.3, 0.45),
    _StarPoint(0.97, 0.57, 1.9, 0.58, isSparkle: true),
    _StarPoint(0.025, 0.69, 1.2, 0.45),
    _StarPoint(0.03, 0.835, 2.0, 0.62, isSparkle: true),
    _StarPoint(0.965, 0.83, 1.3, 0.55),
  ];

  double _wrapAxis(double value, double extent) {
    if (extent <= 0) return value;
    final double wrapped = value % extent;
    return wrapped < 0 ? wrapped + extent : wrapped;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // 0.25x vertical parallax drift + subtle horizontal tab parallax.
    final double parallaxY = -(scrollOffset * 0.25);
    final double parallaxX = horizontalParallax;

    // Soft cosmic nebula glow near bottom-right.
    final Offset bottomGlowCenter = Offset(
      (size.width * 0.88) + (parallaxX * 0.55),
      (size.height * 0.80) + parallaxY,
    );
    final Paint bottomGlow = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          AppColors.primaryPurple.withValues(alpha: 0.28),
          AppColors.primaryPurple.withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromCircle(center: bottomGlowCenter, radius: size.width * 0.55),
      );
    canvas.drawCircle(bottomGlowCenter, size.width * 0.55, bottomGlow);

    if (showConstellations) {
      _drawConstellation(
        canvas,
        size,
        _topConstellation,
        0.22,
        parallaxX * 0.7,
        parallaxY,
      );
      _drawConstellation(
        canvas,
        size,
        _bottomConstellation,
        0.30,
        parallaxX * 0.85,
        parallaxY,
      );
    }

    final double? cyclePhase = ambient?.value;
    final double? twinklePhase =
        cyclePhase != null ? (cyclePhase * 3.0) % 1.0 : null;

    for (int i = 0; i < _stars.length; i++) {
      final _StarPoint star = _stars[i];
      // Distant stars wrap cleanly on both axes for continuous multi-tab sky.
      final double x = _wrapAxis(
        (star.dx * size.width) + (parallaxX * (star.isSparkle ? 1.0 : 0.65)),
        size.width,
      );
      final double y = _wrapAxis(
        (star.dy * size.height) + (parallaxY * 0.7),
        size.height,
      );
      final Offset center = Offset(x, y);

      double effectiveAlpha = star.alpha;
      double armScale = 1.0;

      if (star.isSparkle && twinklePhase != null) {
        final double wave =
            0.5 + 0.5 * math.sin((twinklePhase * math.pi * 2) + (i * 1.15));
        effectiveAlpha = (star.alpha * (0.50 + 0.55 * wave)).clamp(0.15, 1.0);
        armScale = 0.88 + 0.18 * wave;
      }

      final Paint starPaint = Paint()
        ..color = Colors.white.withValues(alpha: effectiveAlpha);

      if (star.isSparkle) {
        _drawSparkle(canvas, center, star.radius * 2.5 * armScale, starPaint);
      } else {
        canvas.drawCircle(center, star.radius, starPaint);
      }
    }

    // Occasional diagonal shooting-star comets across the upper sky (ambient only).
    if (cyclePhase != null) {
      _maybeDrawComet(
        canvas: canvas,
        size: size,
        cyclePhase: cyclePhase,
        windowStart: 0.12,
        windowEnd: 0.23,
        startNormalized: const Offset(0.86, 0.05),
        endNormalized: const Offset(0.28, 0.23),
        parallaxX: parallaxX * 0.5,
        parallaxY: parallaxY * 0.5,
      );
      _maybeDrawComet(
        canvas: canvas,
        size: size,
        cyclePhase: cyclePhase,
        windowStart: 0.64,
        windowEnd: 0.74,
        startNormalized: const Offset(0.12, 0.07),
        endNormalized: const Offset(0.66, 0.24),
        parallaxX: parallaxX * 0.5,
        parallaxY: parallaxY * 0.5,
      );
    }

    if (showMoon) {
      _drawCrescentMoon(
        canvas,
        Offset(
          (size.width * 0.885) + (parallaxX * 0.85),
          math.min(size.height * 0.062, 58) + parallaxY,
        ),
        17,
      );
    }
  }

  void _maybeDrawComet({
    required Canvas canvas,
    required Size size,
    required double cyclePhase,
    required double windowStart,
    required double windowEnd,
    required Offset startNormalized,
    required Offset endNormalized,
    required double parallaxX,
    required double parallaxY,
  }) {
    if (cyclePhase < windowStart || cyclePhase > windowEnd) {
      return;
    }

    final double localT =
        ((cyclePhase - windowStart) / (windowEnd - windowStart)).clamp(0.0, 1.0);
    final double eased = Curves.easeOutCubic.transform(localT);
    final double envelope = math.sin(localT * math.pi).clamp(0.0, 1.0);
    if (envelope <= 0.01) return;

    final Offset start = Offset(
      (startNormalized.dx * size.width) + parallaxX,
      (startNormalized.dy * size.height) + parallaxY,
    );
    final Offset end = Offset(
      (endNormalized.dx * size.width) + parallaxX,
      (endNormalized.dy * size.height) + parallaxY,
    );

    final Offset head = Offset.lerp(start, end, eased)!;
    final Offset tail = Offset.lerp(start, end, (eased - 0.26).clamp(0.0, 1.0))!;

    // Soft outer comet glow trail.
    final Paint glowTrail = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: <Color>[
          AppColors.moonLavender.withValues(alpha: 0.0),
          AppColors.orchidPink.withValues(alpha: 0.22 * envelope),
          Colors.white.withValues(alpha: 0.42 * envelope),
        ],
      ).createShader(Rect.fromPoints(tail, head))
      ..strokeWidth = 5.2
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(tail, head, glowTrail);

    // Crisp luminous inner comet streak.
    final Paint coreTrail = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: <Color>[
          Colors.white.withValues(alpha: 0.0),
          AppColors.moonLavender.withValues(alpha: 0.55 * envelope),
          Colors.white.withValues(alpha: 0.92 * envelope),
        ],
      ).createShader(Rect.fromPoints(tail, head))
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(tail, head, coreTrail);

    // Subtle trailing stardust flecks along the tail.
    for (int i = 1; i <= 3; i++) {
      final double dustT = (1.0 - (i * 0.24)).clamp(0.0, 1.0);
      final Offset dustPos = Offset.lerp(tail, head, dustT)! +
          Offset(i.isEven ? 2.5 : -2.2, i * 1.4);
      canvas.drawCircle(
        dustPos,
        1.25 - (i * 0.2),
        Paint()
          ..color = AppColors.moonLavender.withValues(
            alpha: (0.65 - (i * 0.14)) * envelope,
          ),
      );
    }

    // Glowing comet head halo + 4-point star glint.
    final Paint headHalo = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          Colors.white.withValues(alpha: 0.85 * envelope),
          AppColors.goldAccent.withValues(alpha: 0.30 * envelope),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: head, radius: 10));
    canvas.drawCircle(head, 10, headHalo);

    _drawSparkle(
      canvas,
      head,
      4.5 * (0.7 + 0.3 * envelope),
      Paint()..color = Colors.white.withValues(alpha: 0.95 * envelope),
    );
  }

  void _drawConstellation(
    Canvas canvas,
    Size size,
    List<Offset> normalizedPoints,
    double lineAlpha,
    double parallaxX,
    double parallaxY,
  ) {
    final List<Offset> points = normalizedPoints
        .map(
          (Offset p) => Offset(
            (p.dx * size.width) + parallaxX,
            (p.dy * size.height) + parallaxY,
          ),
        )
        .toList(growable: false);

    final Paint linePaint = Paint()
      ..color = AppColors.moonLavender.withValues(alpha: lineAlpha)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    for (int i = 0; i < points.length - 1; i++) {
      canvas.drawLine(points[i], points[i + 1], linePaint);
    }

    final Paint dotPaint = Paint()
      ..color = Colors.white.withValues(alpha: (lineAlpha + 0.28).clamp(0, 1));
    for (final Offset point in points) {
      canvas.drawCircle(point, 2.3, dotPaint);
    }
  }

  void _drawSparkle(Canvas canvas, Offset center, double arm, Paint paint) {
    final Path path = Path()
      ..moveTo(center.dx, center.dy - arm)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + arm, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + arm)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - arm, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - arm)
      ..close();
    canvas.drawPath(path, paint);
  }

  void _drawCrescentMoon(Canvas canvas, Offset center, double radius) {
    final Paint haloPaint = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          AppColors.moonLavender.withValues(alpha: 0.24),
          AppColors.moonLavender.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius * 2.1));
    canvas.drawCircle(center, radius * 2.1, haloPaint);

    final Path fullMoon = Path()
      ..addOval(Rect.fromCircle(center: center, radius: radius));
    final Path cutout = Path()
      ..addOval(
        Rect.fromCircle(
          center: Offset(center.dx + radius * 0.44, center.dy - radius * 0.22),
          radius: radius * 0.88,
        ),
      );
    final Path crescent = Path.combine(
      PathOperation.difference,
      fullMoon,
      cutout,
    );

    final Paint moonPaint = Paint()
      ..color = AppColors.moonLavender.withValues(alpha: 0.94)
      ..style = PaintingStyle.fill;
    canvas.drawPath(crescent, moonPaint);
  }

  @override
  bool shouldRepaint(covariant _CosmicSkyPainter oldDelegate) {
    return oldDelegate.showMoon != showMoon ||
        oldDelegate.showConstellations != showConstellations ||
        oldDelegate.scrollOffset != scrollOffset ||
        oldDelegate.horizontalParallax != horizontalParallax ||
        oldDelegate.ambient != ambient;
  }
}
