import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'cosmic_motion.dart';

/// Deep cosmic indigo gradient wrapper (`#3B2378` -> `#2B1760`) accented with
/// subtle starlight dots, a pale lavender crescent moon, and delicate
/// constellation lines matching the Owli cosmic mockups.
///
/// On real devices (outside `TestWidgetsFlutterBinding`), sparkle stars softly
/// twinkle in opacity via a test-safe repeating [AnimationController].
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
  });

  final Widget child;
  final bool showMoon;
  final bool showConstellations;

  /// Optional override for ambient star twinkle. Defaults to `false` inside
  /// Flutter widget tests and `true` on real devices.
  final bool? enableAmbientMotion;

  @override
  State<CosmicBackground> createState() => _CosmicBackgroundState();
}

class _CosmicBackgroundState extends State<CosmicBackground>
    with SingleTickerProviderStateMixin {
  AnimationController? _twinkleController;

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
      _twinkleController ??= AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 3600),
      );
      if (!_twinkleController!.isAnimating) {
        _twinkleController!.repeat();
      }
    } else if (_twinkleController != null) {
      _twinkleController!.stop();
      _twinkleController!.value = 0.0;
    }
  }

  @override
  void dispose() {
    _twinkleController?.dispose();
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
                    twinkle: _twinkleController,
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
    this.twinkle,
  }) : super(repaint: twinkle);

  final bool showMoon;
  final bool showConstellations;
  final Animation<double>? twinkle;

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

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    // Soft cosmic nebula glow near bottom-right and top-center.
    final Offset bottomGlowCenter = Offset(
      size.width * 0.88,
      size.height * 0.80,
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
      _drawConstellation(canvas, size, _topConstellation, 0.22);
      _drawConstellation(canvas, size, _bottomConstellation, 0.30);
    }

    final double? phase = twinkle?.value;

    for (int i = 0; i < _stars.length; i++) {
      final _StarPoint star = _stars[i];
      final Offset center = Offset(star.dx * size.width, star.dy * size.height);

      double effectiveAlpha = star.alpha;
      double armScale = 1.0;

      if (star.isSparkle && phase != null) {
        final double wave =
            0.5 + 0.5 * math.sin((phase * math.pi * 2) + (i * 1.15));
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

    if (showMoon) {
      _drawCrescentMoon(
        canvas,
        Offset(size.width * 0.885, math.min(size.height * 0.062, 58)),
        17,
      );
    }
  }

  void _drawConstellation(
    Canvas canvas,
    Size size,
    List<Offset> normalizedPoints,
    double lineAlpha,
  ) {
    final List<Offset> points = normalizedPoints
        .map((Offset p) => Offset(p.dx * size.width, p.dy * size.height))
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
        oldDelegate.twinkle != twinkle;
  }
}
