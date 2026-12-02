import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Circular Owli mascot avatar nested inside concentric purple rings.
///
/// Displays `assets/images/owli_logo.png` when present and renders a graceful
/// custom-painted Owli fallback matching the brand mascot if the image asset
/// is not yet bundled.
class OwliMascotBadge extends StatelessWidget {
  const OwliMascotBadge({
    super.key,
    this.size = 64,
    this.assetPath = defaultAssetPath,
    this.showWhiteBorder = false,
    this.showOrbits = false,
  });

  /// Compact preset tailored for screen headers with subtle cosmic orbit rings.
  const OwliMascotBadge.header({
    super.key,
    this.assetPath = defaultAssetPath,
    this.showOrbits = true,
  }) : size = 68,
       showWhiteBorder = false;

  /// Elevated preset tailored for overlapping the top edge of bottom sheets
  /// and modals (e.g. `QuickActionsSheet`, `NewSubjectDialog`).
  const OwliMascotBadge.modal({
    super.key,
    this.assetPath = defaultAssetPath,
  }) : size = 78,
       showWhiteBorder = true,
       showOrbits = false;

  static const String defaultAssetPath = 'assets/images/owli_logo.png';

  final double size;
  final String assetPath;
  final bool showWhiteBorder;
  final bool showOrbits;

  @override
  Widget build(BuildContext context) {
    final double whiteRing = showWhiteBorder ? 4.0 : 0.0;
    final double coreSize = size - (whiteRing * 2);

    final Widget badgeCore = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: showWhiteBorder ? AppColors.cardSurface : Colors.transparent,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.cosmicGradientBottom.withValues(alpha: 0.28),
            blurRadius: showWhiteBorder ? 18 : 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      padding: EdgeInsets.all(whiteRing),
      child: Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF5B4A96),
          border: showWhiteBorder
              ? Border.all(color: AppColors.primaryPurpleLight, width: 2.2)
              : null,
        ),
        padding: EdgeInsets.all(coreSize * 0.065),
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: const Color(0xFFA084E8),
              width: coreSize * 0.045,
            ),
          ),
          padding: EdgeInsets.all(coreSize * 0.03),
          child: ClipOval(
            child: Image.asset(
              assetPath,
              fit: BoxFit.cover,
              errorBuilder: (
                BuildContext context,
                Object error,
                StackTrace? stackTrace,
              ) {
                return const _OwliFallbackEmblem();
              },
            ),
          ),
        ),
      ),
    );

    if (!showOrbits) {
      return Semantics(
        label: 'Owli mascot',
        image: true,
        child: badgeCore,
      );
    }

    final double orbitCanvasSize = size * 1.42;
    return Semantics(
      label: 'Owli mascot',
      image: true,
      child: SizedBox(
        width: orbitCanvasSize,
        height: orbitCanvasSize,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _OrbitRingsPainter()),
              ),
            ),
            badgeCore,
          ],
        ),
      ),
    );
  }
}

class _OrbitRingsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double maxR = size.shortestSide * 0.49;

    final Paint outerOrbit = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    final Paint innerOrbit = Paint()
      ..color = Colors.white.withValues(alpha: 0.24)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.drawCircle(center, maxR, outerOrbit);
    canvas.drawCircle(center, maxR * 0.84, innerOrbit);

    // Subtle orbiting accent dots (gold upper-right, orchid lower-left).
    canvas.drawCircle(
      Offset(center.dx + maxR * 0.68, center.dy - maxR * 0.58),
      3.4,
      Paint()..color = AppColors.goldAccent,
    );
    canvas.drawCircle(
      Offset(center.dx - maxR * 0.70, center.dy + maxR * 0.50),
      3.0,
      Paint()..color = AppColors.orchidPink,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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
