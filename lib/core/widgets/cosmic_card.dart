import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Straight (`0°`) white rounded (`28.0`) card with the signature layered
/// soft-lavender back-plate peeking cleanly behind it and a subtle tactile
/// `100ms` press-down scale (`1.0 -> 0.97`) when [onTap] is provided.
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
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final VoidCallback? onTap;
  final Color color;
  final Color backPlateColor;
  final double borderRadius;
  final bool showBackPlate;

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

    final Widget surface = Material(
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
