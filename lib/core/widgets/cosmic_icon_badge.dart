import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Curated Cosmic Purple gradient tones for [CosmicIconBadge].
enum CosmicBadgeTone {
  violet,
  amber,
  aqua,
  rose,
  emerald;

  /// Deterministically cycles through distinct cosmic tones for list cards.
  static CosmicBadgeTone forIndex(int index) {
    const List<CosmicBadgeTone> cycle = <CosmicBadgeTone>[
      CosmicBadgeTone.violet,
      CosmicBadgeTone.amber,
      CosmicBadgeTone.aqua,
      CosmicBadgeTone.rose,
    ];
    return cycle[index % cycle.length];
  }
}

/// Glowing squircle icon badge with a 2-stop diagonal gradient, translucent rim
/// highlight, soft outer glow, subtle top-left specular sheen, faint corner
/// star sparkles, and a shadowed white foreground [Icon].
class CosmicIconBadge extends StatelessWidget {
  const CosmicIconBadge({
    super.key,
    required this.icon,
    this.tone,
    this.accentColor,
    this.size = 50,
    this.iconSize = 24,
    this.borderRadius,
  });

  final IconData icon;
  final CosmicBadgeTone? tone;
  final Color? accentColor;
  final double size;
  final double iconSize;
  final BorderRadius? borderRadius;

  _BadgePalette _resolvePalette() {
    if (tone != null) {
      return _paletteForTone(tone!);
    }
    if (accentColor != null) {
      return _paletteForAccentColor(accentColor!);
    }
    return _paletteForTone(CosmicBadgeTone.violet);
  }

  static _BadgePalette _paletteForTone(CosmicBadgeTone tone) {
    return switch (tone) {
      CosmicBadgeTone.violet => const _BadgePalette(
        start: Color(0xFF7C3AED),
        end: Color(0xFF4C1D95),
        glow: Color(0xFF7C3AED),
      ),
      CosmicBadgeTone.amber => const _BadgePalette(
        start: Color(0xFFF59E0B),
        end: Color(0xFFD97706),
        glow: Color(0xFFF59E0B),
      ),
      CosmicBadgeTone.aqua => const _BadgePalette(
        start: Color(0xFF06B6D4),
        end: Color(0xFF0284C7),
        glow: Color(0xFF06B6D4),
      ),
      CosmicBadgeTone.rose => const _BadgePalette(
        start: Color(0xFFEC4899),
        end: Color(0xFF9D174D),
        glow: Color(0xFFEC4899),
      ),
      CosmicBadgeTone.emerald => const _BadgePalette(
        start: Color(0xFF10B981),
        end: Color(0xFF047857),
        glow: Color(0xFF10B981),
      ),
    };
  }

  static _BadgePalette _paletteForAccentColor(Color color) {
    final int value = color.toARGB32();
    if (value == AppColors.primaryPurple.toARGB32() ||
        value == AppColors.primaryPurpleLight.toARGB32() ||
        value == AppColors.cosmicViolet.toARGB32() ||
        value == AppColors.cosmicVioletLight.toARGB32() ||
        value == AppColors.lavenderBackPlate.toARGB32()) {
      return _paletteForTone(CosmicBadgeTone.violet);
    }
    if (value == AppColors.goldAccent.toARGB32() ||
        value == AppColors.warmGold.toARGB32()) {
      return _paletteForTone(CosmicBadgeTone.amber);
    }
    if (value == AppColors.cosmicAqua.toARGB32() ||
        value == AppColors.brightAqua.toARGB32()) {
      return _paletteForTone(CosmicBadgeTone.aqua);
    }
    if (value == AppColors.orchidPink.toARGB32() ||
        value == AppColors.destructiveRed.toARGB32()) {
      return _paletteForTone(CosmicBadgeTone.rose);
    }
    if (value == AppColors.positiveMint.toARGB32()) {
      return _paletteForTone(CosmicBadgeTone.emerald);
    }

    final HSLColor hsl = HSLColor.fromColor(color);
    final Color start = hsl
        .withSaturation((hsl.saturation + 0.08).clamp(0.45, 0.95))
        .withLightness(hsl.lightness.clamp(0.46, 0.62))
        .toColor();
    final Color end = hsl
        .withSaturation((hsl.saturation + 0.12).clamp(0.50, 0.98))
        .withLightness((hsl.lightness - 0.18).clamp(0.24, 0.42))
        .toColor();
    return _BadgePalette(start: start, end: end, glow: start);
  }

  @override
  Widget build(BuildContext context) {
    final _BadgePalette palette = _resolvePalette();
    final BorderRadius resolvedRadius =
        borderRadius ?? BorderRadius.circular(16);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: resolvedRadius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[palette.start, palette.end],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.28),
          width: 1.2,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: palette.glow.withValues(alpha: 0.34),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: resolvedRadius,
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            const Positioned.fill(
              child: CustomPaint(painter: _CosmicBadgeSheenPainter()),
            ),
            Icon(
              icon,
              size: iconSize,
              color: Colors.white,
              shadows: <Shadow>[
                Shadow(
                  color: const Color(0xFF1A083D).withValues(alpha: 0.36),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BadgePalette {
  const _BadgePalette({
    required this.start,
    required this.end,
    required this.glow,
  });

  final Color start;
  final Color end;
  final Color glow;
}

class _CosmicBadgeSheenPainter extends CustomPainter {
  const _CosmicBadgeSheenPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Soft top-left specular sheen for a luminous glassy finish.
    final Offset sheenCenter = Offset(size.width * 0.22, size.height * 0.18);
    final double sheenRadius = size.shortestSide * 0.72;
    final Paint sheenPaint = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          Colors.white.withValues(alpha: 0.30),
          Colors.white.withValues(alpha: 0.08),
          Colors.white.withValues(alpha: 0.0),
        ],
        stops: const <double>[0.0, 0.45, 1.0],
      ).createShader(Rect.fromCircle(center: sheenCenter, radius: sheenRadius));
    canvas.drawCircle(sheenCenter, sheenRadius, sheenPaint);

    // Subtle top rim highlight.
    final Paint rimPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Colors.white.withValues(alpha: 0.22),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height * 0.28));
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height * 0.28),
      rimPaint,
    );

    // Two tiny faint 4-point star sparkles in the top-right corner.
    final double primaryArm = (size.shortestSide * 0.095).clamp(2.4, 5.2);
    final Offset primaryPos = Offset(size.width * 0.78, size.height * 0.22);
    _drawFourPointSparkle(
      canvas,
      primaryPos,
      primaryArm,
      Paint()..color = Colors.white.withValues(alpha: 0.62),
    );

    final double secondaryArm = primaryArm * 0.56;
    final Offset secondaryPos = Offset(size.width * 0.66, size.height * 0.15);
    _drawFourPointSparkle(
      canvas,
      secondaryPos,
      secondaryArm,
      Paint()..color = Colors.white.withValues(alpha: 0.36),
    );
  }

  void _drawFourPointSparkle(
    Canvas canvas,
    Offset center,
    double arm,
    Paint paint,
  ) {
    final Path path = Path()
      ..moveTo(center.dx, center.dy - arm)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + arm, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + arm)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - arm, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - arm)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CosmicBadgeSheenPainter oldDelegate) => false;
}
