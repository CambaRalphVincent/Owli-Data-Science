import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Straight (`0°`) white rounded (`28.0`) card with the signature layered
/// soft-lavender back-plate peeking cleanly behind it, a subtle tactile
/// `100ms` press-down scale (`1.0 -> 0.97`) when [onTap] is provided, and an
/// optional finite `1100ms` holographic specular sheen on mount
/// ([enableShimmer]).
class CosmicCard extends StatefulWidget {
  const CosmicCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.margin,
    this.onTap,
    this.color = AppColors.cardSurface,
    this.backPlateColor = AppColors.lavenderBackPlate,
    this.borderRadius = AppSpacing.radiusCard,
    this.showBackPlate = true,
    this.enableShimmer = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color color;
  final Color backPlateColor;
  final double borderRadius;
  final bool showBackPlate;

  /// When `true`, sweeps a single finite `1100ms` diagonal specular light
  /// sheen across the card surface on mount.
  final bool enableShimmer;

  @override
  State<CosmicCard> createState() => _CosmicCardState();
}

class _CosmicCardState extends State<CosmicCard> {
  bool _isPressed = false;

  void _setPressed(bool pressed) {
    if (_isPressed == pressed) return;
    setState(() => _isPressed = pressed);
  }

  @override
  void didUpdateWidget(covariant CosmicCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onTap == null && _isPressed) {
      _isPressed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(widget.borderRadius);
    final bool interactive = widget.onTap != null;

    Widget surface = Material(
      color: widget.color,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        onHighlightChanged: interactive ? _setPressed : null,
        borderRadius: radius,
        child: Padding(
          padding: widget.padding,
          child: widget.child,
        ),
      ),
    );

    if (widget.enableShimmer) {
      surface = ClipRRect(
        borderRadius: radius,
        child: Stack(
          fit: StackFit.passthrough,
          children: <Widget>[
            surface,
            Positioned.fill(
              child: IgnorePointer(
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0.0, end: 1.0),
                  duration: const Duration(milliseconds: 1100),
                  curve: Curves.easeInOutCubic,
                  builder: (BuildContext context, double t, Widget? _) {
                    if (t <= 0.0 || t >= 1.0) {
                      return const SizedBox.shrink();
                    }
                    return CustomPaint(
                      painter: _HolographicShimmerPainter(progress: t),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      );
    }

    final Widget decoratedSurface = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.cosmicGradientBottom.withValues(alpha: 0.18),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: surface,
    );

    Widget card = widget.showBackPlate
        ? Stack(
            children: <Widget>[
              // Top-right soft lavender back-plate peek (0° straight).
              Positioned(
                left: 20,
                right: 10,
                top: 0,
                bottom: 18,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: widget.backPlateColor.withValues(alpha: 0.78),
                    borderRadius: radius,
                  ),
                ),
              ),
              // Bottom-left soft lavender back-plate peek (0° straight).
              Positioned(
                left: 10,
                right: 22,
                top: 18,
                bottom: 0,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: widget.backPlateColor.withValues(alpha: 0.85),
                    borderRadius: radius,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: decoratedSurface,
              ),
            ],
          )
        : decoratedSurface;

    if (interactive) {
      card = AnimatedScale(
        scale: _isPressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 100),
        curve: Curves.easeOutCubic,
        child: card,
      );
    }

    if (widget.margin != null) {
      return Padding(padding: widget.margin!, child: card);
    }
    return card;
  }
}

class _HolographicShimmerPainter extends CustomPainter {
  const _HolographicShimmerPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final double envelope = math.sin(progress * math.pi).clamp(0.0, 1.0);
    if (envelope <= 0.01) return;

    final double bandWidth = size.width * 0.44;
    final double travelX =
        (-bandWidth) + ((size.width + (bandWidth * 2)) * progress);

    canvas.save();
    canvas.translate(travelX, size.height * 0.5);
    canvas.rotate(-0.34);

    final Rect bandRect = Rect.fromCenter(
      center: Offset.zero,
      width: bandWidth,
      height: size.longestSide * 1.8,
    );

    final Paint sheenPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: <Color>[
          Colors.white.withValues(alpha: 0.0),
          AppColors.lavenderBackPlate.withValues(alpha: 0.24 * envelope),
          Colors.white.withValues(alpha: 0.62 * envelope),
          AppColors.orchidPink.withValues(alpha: 0.16 * envelope),
          AppColors.goldAccent.withValues(alpha: 0.12 * envelope),
          Colors.white.withValues(alpha: 0.0),
        ],
        stops: const <double>[0.0, 0.26, 0.50, 0.68, 0.82, 1.0],
      ).createShader(bandRect);

    canvas.drawRect(bandRect, sheenPaint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HolographicShimmerPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
