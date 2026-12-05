import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import 'cosmic_motion.dart';

/// Circular Owli mascot avatar nested inside concentric purple rings.
///
/// Displays `assets/images/owli_logo.png` when present and renders a graceful
/// custom-painted Owli fallback matching the brand mascot if the image asset
/// is not yet bundled.
///
/// - [OwliMascotBadge.header] gently floats vertically (`±3.5px`, `2.8s` sine
///   wave) on real devices while staying idle in widget tests.
/// - When [showOrbits] is `true` and ambient motion is active on real devices,
///   the concentric orbital rings and gold/orchid dots slowly counter-rotate
///   (`~18s` full revolution) around the upright Owli emblem.
/// - [OwliMascotBadge.modal] plays a finite `420ms` `Curves.easeOutBack`
///   spring pop-in when mounted.
class OwliMascotBadge extends StatefulWidget {
  const OwliMascotBadge({
    super.key,
    this.size = 64,
    this.assetPath = defaultAssetPath,
    this.showWhiteBorder = false,
    this.showOrbits = false,
    this.enableAmbientMotion,
  }) : _animateFloat = false,
       _animatePopIn = false;

  /// Compact preset tailored for screen headers with subtle cosmic orbit rings
  /// and ambient vertical float on real devices.
  const OwliMascotBadge.header({
    super.key,
    this.assetPath = defaultAssetPath,
    this.showOrbits = true,
    this.enableAmbientMotion,
  }) : size = 68,
       showWhiteBorder = false,
       _animateFloat = true,
       _animatePopIn = false;

  /// Elevated preset tailored for overlapping the top edge of bottom sheets
  /// and modals (e.g. `QuickActionsSheet`, `NewSubjectDialog`) with a finite
  /// `420ms` spring pop-in.
  const OwliMascotBadge.modal({
    super.key,
    this.assetPath = defaultAssetPath,
  }) : size = 78,
       showWhiteBorder = true,
       showOrbits = false,
       enableAmbientMotion = false,
       _animateFloat = false,
       _animatePopIn = true;

  static const String defaultAssetPath = 'assets/images/owli_logo.png';

  final double size;
  final String assetPath;
  final bool showWhiteBorder;
  final bool showOrbits;

  /// Optional override for ambient floating and orbital rotation.
  /// Defaults to `false` inside widget tests and `true` on real devices.
  final bool? enableAmbientMotion;

  final bool _animateFloat;
  final bool _animatePopIn;

  @override
  State<OwliMascotBadge> createState() => _OwliMascotBadgeState();
}

class _OwliMascotBadgeState extends State<OwliMascotBadge>
    with TickerProviderStateMixin {
  static const Duration _floatPeriod = Duration(milliseconds: 2800);
  static const Duration _orbitPeriod = Duration(seconds: 18);

  AnimationController? _floatController;
  AnimationController? _orbitController;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAmbientControllers();
  }

  @override
  void didUpdateWidget(covariant OwliMascotBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget._animateFloat != widget._animateFloat ||
        oldWidget.showOrbits != widget.showOrbits ||
        oldWidget.enableAmbientMotion != widget.enableAmbientMotion) {
      _syncAmbientControllers();
    }
  }

  void _syncAmbientControllers() {
    final bool allowAmbient = shouldRunCosmicAmbientMotion(
      context,
      enableAmbientMotion: widget.enableAmbientMotion,
    );

    final bool shouldFloat = widget._animateFloat && allowAmbient;
    if (shouldFloat) {
      _floatController ??= AnimationController(
        vsync: this,
        duration: _floatPeriod,
      );
      if (!_floatController!.isAnimating) {
        _floatController!.value = cosmicAmbientPhase(_floatPeriod);
        _floatController!.repeat();
      }
    } else if (_floatController != null) {
      _floatController!.stop(canceled: false);
    }

    final bool shouldOrbit = widget.showOrbits && allowAmbient;
    if (shouldOrbit) {
      _orbitController ??= AnimationController(
        vsync: this,
        duration: _orbitPeriod,
      );
      if (!_orbitController!.isAnimating) {
        _orbitController!.value = cosmicAmbientPhase(_orbitPeriod);
        _orbitController!.repeat();
      }
    } else if (_orbitController != null) {
      _orbitController!.stop(canceled: false);
    }
  }

  @override
  void dispose() {
    _floatController?.dispose();
    _orbitController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double whiteRing = widget.showWhiteBorder ? 4.0 : 0.0;

    final Widget badgeCore = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: widget.showWhiteBorder
            ? AppColors.cardSurface
            : Colors.transparent,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.cosmicGradientBottom.withValues(alpha: 0.28),
            blurRadius: widget.showWhiteBorder ? 18 : 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: EdgeInsets.all(whiteRing),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF5B4A96),
          border: widget.showWhiteBorder
              ? Border.all(color: AppColors.primaryPurpleLight, width: 2.0)
              : null,
        ),
        child: ClipOval(
          child: Transform.scale(
            scale: 1.24,
            child: Image.asset(
              widget.assetPath,
              fit: BoxFit.cover,
              errorBuilder: (
                BuildContext context,
                Object error,
                StackTrace? stackTrace,
              ) {
                return Transform.scale(
                  scale: 1 / 1.24,
                  child: const _OwliFallbackEmblem(),
                );
              },
            ),
          ),
        ),
      ),
    );

    Widget content;
    if (!widget.showOrbits) {
      content = badgeCore;
    } else {
      final double orbitCanvasSize = widget.size * 1.42;
      content = SizedBox(
        width: orbitCanvasSize,
        height: orbitCanvasSize,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _OrbitRingsPainter(rotation: _orbitController),
                  ),
                ),
              ),
            ),
            badgeCore,
          ],
        ),
      );
    }

    if (widget._animatePopIn) {
      content = TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutBack,
        child: content,
        builder: (BuildContext context, double value, Widget? animatedChild) {
          final double scale = 0.78 + (0.22 * value);
          final double opacity = (value / 0.55).clamp(0.0, 1.0);
          return Opacity(
            opacity: opacity,
            child: Transform.scale(scale: scale, child: animatedChild),
          );
        },
      );
    }

    final AnimationController? floatController = _floatController;
    if (floatController != null) {
      content = AnimatedBuilder(
        animation: floatController,
        child: content,
        builder: (BuildContext context, Widget? animatedChild) {
          final double dy = math.sin(floatController.value * math.pi * 2) * 3.5;
          return Transform.translate(
            offset: Offset(0, dy),
            child: animatedChild,
          );
        },
      );
    }

    return Semantics(
      label: 'Owli mascot',
      image: true,
      child: content,
    );
  }
}

class _OrbitRingsPainter extends CustomPainter {
  const _OrbitRingsPainter({this.rotation}) : super(repaint: rotation);

  final Animation<double>? rotation;

  // Resting angles matching the Figma mockups (gold upper-right, orchid lower-left).
  static const double _goldBaseAngle = -0.71;
  static const double _orchidBaseAngle = 2.52;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double maxR = size.shortestSide * 0.49;
    final double innerR = maxR * 0.84;
    final double phase = rotation?.value ?? 0.0;
    final double fullTurn = phase * math.pi * 2;

    final Paint outerOrbit = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    final Paint innerOrbit = Paint()
      ..color = Colors.white.withValues(alpha: 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawCircle(center, maxR, outerOrbit);
    canvas.drawCircle(center, innerR, innerOrbit);

    // Counter-rotating luminous orbital arc highlights.
    final double outerArcAngle = _orchidBaseAngle - fullTurn;
    final double innerArcAngle = _goldBaseAngle + fullTurn;

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: maxR),
      outerArcAngle - 0.65,
      1.1,
      false,
      Paint()
        ..color = AppColors.orchidPink.withValues(alpha: 0.42)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: innerR),
      innerArcAngle - 0.55,
      0.95,
      false,
      Paint()
        ..color = AppColors.goldAccent.withValues(alpha: 0.48)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );

    // Orbiting accent dots (gold clockwise on inner ring, orchid counter-clockwise on outer ring).
    final Offset goldPos = Offset(
      center.dx + (innerR * math.cos(innerArcAngle)),
      center.dy + (innerR * math.sin(innerArcAngle)),
    );
    final Offset orchidPos = Offset(
      center.dx + (maxR * math.cos(outerArcAngle)),
      center.dy + (maxR * math.sin(outerArcAngle)),
    );

    canvas.drawCircle(
      goldPos,
      5.2,
      Paint()..color = AppColors.goldAccent.withValues(alpha: 0.24),
    );
    canvas.drawCircle(goldPos, 3.4, Paint()..color = AppColors.goldAccent);

    canvas.drawCircle(
      orchidPos,
      4.8,
      Paint()..color = AppColors.orchidPink.withValues(alpha: 0.24),
    );
    canvas.drawCircle(orchidPos, 3.0, Paint()..color = AppColors.orchidPink);
  }

  @override
  bool shouldRepaint(covariant _OrbitRingsPainter oldDelegate) {
    return oldDelegate.rotation != rotation;
  }
}

class _OwliFallbackEmblem extends StatelessWidget {
  const _OwliFallbackEmblem();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _OwliMascotPainter(),
      child: const SizedBox.expand(),
    );
  }
}

class _OwliMascotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double r = size.shortestSide * 0.5;

    // Deep cosmic backdrop inside inner ring.
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF5B4A96),
    );

    final Paint lavenderBody = Paint()..color = const Color(0xFFE7D4FA);
    final Paint outlinePaint = Paint()
      ..color = const Color(0xFF241152)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (r * 0.065).clamp(1.0, 2.2)
      ..strokeJoin = StrokeJoin.round;

    // Rounded owl head/body.
    final Rect bodyRect = Rect.fromCenter(
      center: Offset(center.dx, center.dy + r * 0.10),
      width: r * 1.62,
      height: r * 1.66,
    );
    canvas.drawOval(bodyRect, lavenderBody);

    // Triangular ear tufts with crisp outline.
    final Path leftEar = Path()
      ..moveTo(center.dx - r * 0.60, center.dy - r * 0.34)
      ..lineTo(center.dx - r * 0.48, center.dy - r * 0.78)
      ..lineTo(center.dx - r * 0.14, center.dy - r * 0.56)
      ..close();
    final Path rightEar = Path()
      ..moveTo(center.dx + r * 0.60, center.dy - r * 0.34)
      ..lineTo(center.dx + r * 0.48, center.dy - r * 0.78)
      ..lineTo(center.dx + r * 0.14, center.dy - r * 0.56)
      ..close();
    canvas.drawPath(leftEar, lavenderBody);
    canvas.drawPath(rightEar, lavenderBody);
    canvas.drawPath(leftEar, outlinePaint);
    canvas.drawPath(rightEar, outlinePaint);

    // Big expressive eyes with soft purple outer rim, white sclera, indigo
    // pupil, and crisp white highlight.
    final double eyeX = r * 0.36;
    final double eyeY = center.dy - r * 0.04;
    final double eyeOuterR = r * 0.34;
    final Paint eyeRim = Paint()..color = const Color(0xFF9F81D9);
    final Paint sclera = Paint()..color = Colors.white;
    final Paint pupil = Paint()..color = const Color(0xFF2B2058);
    final Paint glint = Paint()..color = Colors.white;

    for (final double sign in const <double>[-1, 1]) {
      final Offset eyeCenter = Offset(center.dx + sign * eyeX, eyeY);
      canvas.drawCircle(eyeCenter, eyeOuterR, eyeRim);
      canvas.drawCircle(eyeCenter, eyeOuterR * 0.80, sclera);
      canvas.drawCircle(eyeCenter, eyeOuterR * 0.52, pupil);
      canvas.drawCircle(
        Offset(
          eyeCenter.dx + eyeOuterR * 0.22,
          eyeCenter.dy - eyeOuterR * 0.18,
        ),
        eyeOuterR * 0.18,
        glint,
      );
    }

    // Golden triangular beak with dark outline.
    final Path beak = Path()
      ..moveTo(center.dx - r * 0.16, center.dy + r * 0.18)
      ..lineTo(center.dx + r * 0.16, center.dy + r * 0.18)
      ..lineTo(center.dx, center.dy + r * 0.48)
      ..close();
    canvas.drawPath(beak, Paint()..color = AppColors.goldAccent);
    canvas.drawPath(beak, outlinePaint);

    // Three subtle lavender feather spots on belly.
    final Paint spotPaint = Paint()..color = const Color(0xFF9F81D9);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + r * 0.65),
        width: r * 0.24,
        height: r * 0.14,
      ),
      spotPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx - r * 0.22, center.dy + r * 0.78),
        width: r * 0.22,
        height: r * 0.13,
      ),
      spotPaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx + r * 0.22, center.dy + r * 0.78),
        width: r * 0.22,
        height: r * 0.13,
      ),
      spotPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
