import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Small decorative pill with a subtle tilt (`-3°` to `+3°`), colored dot,
/// and short label (e.g. `"Keep it up!"`, `"Catch a thought"`, `"Flip and learn"`).
///
/// Strictly intended for decorative header accents; cards and form inputs
/// remain straight (`0°`).
class FloatingTagPill extends StatelessWidget {
  const FloatingTagPill({
    super.key,
    required this.label,
    this.dotColor = AppColors.goldAccent,
    this.backgroundColor = AppColors.cardSurface,
    this.textColor = AppColors.deepPlum,
    this.tiltDegrees = -2.0,
  });

  final String label;
  final Color dotColor;
  final Color backgroundColor;
  final Color textColor;

  /// Decorative tilt in degrees, clamped strictly between `-3.0` and `+3.0`.
  final double tiltDegrees;

  @override
  Widget build(BuildContext context) {
    final double clampedDegrees = tiltDegrees.clamp(-3.0, 3.0);
    final double radians = clampedDegrees * math.pi / 180.0;

    return Transform.rotate(
      angle: radians,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: AppColors.cosmicGradientBottom.withValues(alpha: 0.22),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                color: textColor,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.1,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
