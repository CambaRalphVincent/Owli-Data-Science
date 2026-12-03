import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../widgets/cosmic_motion.dart';
import '../widgets/owli_mascot_badge.dart';

/// MVP quick-creation destinations offered inside [QuickActionsSheet].
enum QuickActionType {
  newNote,
  newDeck,
  newSubject,
}

/// Presents [QuickActionsSheet] over a dimmed cosmic scrim and resolves to the
/// selected [QuickActionType], or `null` if dismissed.
Future<QuickActionType?> showQuickActionsSheet(BuildContext context) {
  return showModalBottomSheet<QuickActionType>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0xFF140933).withValues(alpha: 0.72),
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const QuickActionsSheet(),
  );
}

/// Cosmic Purple white bottom sheet matching the Owli Quick Actions mockup:
/// overlapping expressive [OwliMascotBadge], `"Quick Actions"` title, close
/// `X` button, `"Instant Shortcuts"` heading, and ONLY the 3 MVP instant
/// shortcut tiles (`+ New Note`, `+ New Deck`, `+ New Subject`).
class QuickActionsSheet extends StatefulWidget {
  const QuickActionsSheet({
    super.key,
    this.onActionSelected,
    this.enableAmbientMotion,
  });

  /// Optional callback invoked when a shortcut is tapped. When omitted, the
  /// sheet pops with the selected [QuickActionType].
  final ValueChanged<QuickActionType>? onActionSelected;

  /// Optional override for the continuous cosmic aura & orbiting sparkles loop.
  /// Defaults to `false` inside `TestWidgetsFlutterBinding` so `pumpAndSettle()`
  /// finishes immediately, and `true` on real devices.
  final bool? enableAmbientMotion;

  @override
  State<QuickActionsSheet> createState() => _QuickActionsSheetState();
}

class _QuickActionsSheetState extends State<QuickActionsSheet>
    with TickerProviderStateMixin {
  static const double _badgeSize = 78;
  static const double _badgeOverlap = _badgeSize / 2;
  static const double _auraCanvasSize = 152;

  static const int _entranceDelayMs = 140;
  static const int _entranceActiveMs = 650;
  static const int _entranceTotalMs = _entranceDelayMs + _entranceActiveMs;
  static const Duration _ambientPeriod = Duration(milliseconds: 3200);

  late final AnimationController _entranceController;
  late final CurvedAnimation _entranceActiveWindow;
  late final CurvedAnimation _entranceOpacity;
  late final Animation<double> _entranceScale;
  late final Animation<double> _bounceOffsetY;
  late final Animation<double> _wiggleAngleRad;

  late final AnimationController _flareController;
  late final CurvedAnimation _flareAnimation;

  AnimationController? _ambientController;
  QuickActionType? _pressedAction;

  @override
  void initState() {
    super.initState();
    const double startFraction = _entranceDelayMs / _entranceTotalMs;

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _entranceTotalMs),
    );

    _entranceActiveWindow = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(startFraction, 1.0),
    );

    _entranceOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(
        startFraction,
        (_entranceDelayMs + 130) / _entranceTotalMs,
        curve: Curves.easeOut,
      ),
    );

    _entranceScale = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 0.6, end: 1.12)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 48,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1.12, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 52,
      ),
    ]).animate(_entranceActiveWindow);

    _bounceOffsetY = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 0.0, end: -18.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 36,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: -18.0, end: 3.0)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 34,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 3.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 30,
      ),
    ]).animate(_entranceActiveWindow);

    const double degToRad = math.pi / 180.0;
    _wiggleAngleRad = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 0.0, end: -10.0 * degToRad)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 22,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: -10.0 * degToRad, end: 8.0 * degToRad)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 28,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 8.0 * degToRad, end: -4.0 * degToRad)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 26,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: -4.0 * degToRad, end: 0.0)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 24,
      ),
    ]).animate(_entranceActiveWindow);

    _flareController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 160),
    );
    _flareAnimation = CurvedAnimation(
      parent: _flareController,
      curve: Curves.easeOutCubic,
    );

    _entranceController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAmbientController();
  }

  @override
  void didUpdateWidget(covariant QuickActionsSheet oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enableAmbientMotion != widget.enableAmbientMotion) {
      _syncAmbientController();
    }
  }

  void _syncAmbientController() {
    final bool shouldAnimate = shouldRunCosmicAmbientMotion(
      context,
      enableAmbientMotion: widget.enableAmbientMotion,
    );

    if (shouldAnimate) {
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
    _flareAnimation.dispose();
    _flareController.dispose();
    _entranceOpacity.dispose();
    _entranceActiveWindow.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  void _select(BuildContext context, QuickActionType action) {
    if (widget.onActionSelected != null) {
      widget.onActionSelected!(action);
      return;
    }
    Navigator.of(context).pop(action);
  }

  void _onTileHighlightChanged(QuickActionType action, bool highlighted) {
    if (highlighted) {
      if (_pressedAction != action) {
        setState(() => _pressedAction = action);
      }
      _flareController.forward();
    } else if (_pressedAction == action) {
      setState(() => _pressedAction = null);
      _flareController.reverse();
    }
  }

  double get _reactionTurns {
    return switch (_pressedAction) {
      QuickActionType.newNote => -8.0 / 360.0,
      QuickActionType.newDeck => 0.0,
      QuickActionType.newSubject => 8.0 / 360.0,
      null => 0.0,
    };
  }

  double get _reactionScale => _pressedAction != null ? 1.10 : 1.0;

  @override
  Widget build(BuildContext context) {
    final Listenable mascotMotion = _ambientController != null
        ? Listenable.merge(<Listenable>[
            _entranceController,
            _ambientController!,
          ])
        : _entranceController;

    final Listenable auraRepaint = _ambientController != null
        ? Listenable.merge(<Listenable>[
            _ambientController!,
            _flareAnimation,
          ])
        : _flareAnimation;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
        child: Stack(
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: _badgeOverlap),
              child: CosmicModalEntrance(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppColors.cardSurface,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: AppColors.cosmicGradientBottom.withValues(
                          alpha: 0.34,
                        ),
                        blurRadius: 32,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        SizedBox(
                          height: 38,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: IconButton(
                              key: const ValueKey('quick_actions_close_button'),
                              tooltip: 'Close',
                              onPressed: () => Navigator.of(context).pop(),
                              style: IconButton.styleFrom(
                                backgroundColor: AppColors.softLavender,
                                foregroundColor: AppColors.deepPlum,
                                fixedSize: const Size(38, 38),
                                padding: EdgeInsets.zero,
                              ),
                              icon: const Icon(Icons.close_rounded, size: 20),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Quick Actions',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.deepPlum,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'Instant Shortcuts',
                          style: TextStyle(
                            color: AppColors.mutedPlum,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: _ShortcutCard(
                                key: const ValueKey('quick_action_new_note'),
                                label: '+ New Note',
                                backgroundColor: AppColors.softLavender,
                                iconColor: AppColors.deepPlum,
                                textColor: AppColors.deepPlum,
                                icon: Icons.description_outlined,
                                onHighlightChanged: (bool pressed) =>
                                    _onTileHighlightChanged(
                                      QuickActionType.newNote,
                                      pressed,
                                    ),
                                onTap: () =>
                                    _select(context, QuickActionType.newNote),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _ShortcutCard(
                                key: const ValueKey('quick_action_new_deck'),
                                label: '+ New Deck',
                                backgroundColor: AppColors.primaryPurple,
                                iconColor: AppColors.primaryPurple,
                                textColor: Colors.white,
                                icon: Icons.filter_none_rounded,
                                onHighlightChanged: (bool pressed) =>
                                    _onTileHighlightChanged(
                                      QuickActionType.newDeck,
                                      pressed,
                                    ),
                                onTap: () =>
                                    _select(context, QuickActionType.newDeck),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _ShortcutCard(
                                key: const ValueKey('quick_action_new_subject'),
                                label: '+ New Subject',
                                backgroundColor: AppColors.warmCream,
                                iconColor: AppColors.warmCreamForeground,
                                textColor: AppColors.warmCreamForeground,
                                icon: Icons.folder_outlined,
                                onHighlightChanged: (bool pressed) =>
                                    _onTileHighlightChanged(
                                      QuickActionType.newSubject,
                                      pressed,
                                    ),
                                onTap: () => _select(
                                  context,
                                  QuickActionType.newSubject,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              width: _badgeSize,
              height: _badgeSize,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: <Widget>[
                  Positioned(
                    width: _auraCanvasSize,
                    height: _auraCanvasSize,
                    child: IgnorePointer(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          key: const ValueKey('quick_actions_cosmic_aura'),
                          painter: _QuickActionsCosmicAuraPainter(
                            repaint: auraRepaint,
                            ambient: _ambientController,
                            flare: _flareAnimation,
                          ),
                        ),
                      ),
                    ),
                  ),
                  AnimatedBuilder(
                    animation: mascotMotion,
                    builder: (BuildContext context, Widget? child) {
                      final double ambientFloatY = _ambientController != null
                          ? math.sin(
                                _ambientController!.value * math.pi * 2,
                              ) *
                              3.2
                          : 0.0;
                      return Opacity(
                        opacity: _entranceOpacity.value.clamp(0.0, 1.0),
                        child: Transform.translate(
                          offset: Offset(
                            0,
                            _bounceOffsetY.value + ambientFloatY,
                          ),
                          child: Transform.scale(
                            scale: _entranceScale.value,
                            child: Transform.rotate(
                              angle: _wiggleAngleRad.value,
                              child: child,
                            ),
                          ),
                        ),
                      );
                    },
                    child: AnimatedRotation(
                      key: const ValueKey('quick_actions_mascot_rotation'),
                      turns: _reactionTurns,
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutCubic,
                      child: AnimatedScale(
                        key: const ValueKey('quick_actions_mascot_scale'),
                        scale: _reactionScale,
                        duration: const Duration(milliseconds: 160),
                        curve: Curves.easeOutCubic,
                        child: const OwliMascotBadge.modal(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionsCosmicAuraPainter extends CustomPainter {
  const _QuickActionsCosmicAuraPainter({
    required Listenable repaint,
    required this.ambient,
    required this.flare,
  }) : super(repaint: repaint);

  final Animation<double>? ambient;
  final Animation<double> flare;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);
    final double phase = ambient?.value ?? 0.0;
    final double fullTurn = phase * math.pi * 2;
    final double pulse = 0.5 + (0.5 * math.sin(fullTurn));
    final double flareValue = flare.value.clamp(0.0, 1.0);

    // 1. Glowing radial purple/gold aura halo behind Owli.
    final double haloRadius =
        (size.shortestSide * 0.44) * (0.94 + (0.08 * pulse) + (0.12 * flareValue));
    final double haloBoost = 1.0 + (0.48 * flareValue);

    final Paint haloPaint = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          AppColors.goldAccent.withValues(
            alpha: ((0.22 + 0.10 * pulse) * haloBoost).clamp(0.0, 0.72),
          ),
          AppColors.primaryPurpleLight.withValues(
            alpha: ((0.38 + 0.14 * pulse) * haloBoost).clamp(0.0, 0.85),
          ),
          AppColors.orchidPink.withValues(
            alpha: ((0.18 + 0.08 * pulse) * haloBoost).clamp(0.0, 0.55),
          ),
          AppColors.primaryPurple.withValues(alpha: 0.0),
        ],
        stops: const <double>[0.0, 0.46, 0.74, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: haloRadius));
    canvas.drawCircle(center, haloRadius, haloPaint);

    // 2. Two counter-rotating dotted orbital rings.
    final double innerRingR = size.shortestSide * 0.35;
    final double outerRingR = size.shortestSide * 0.43;

    _drawDottedOrbitRing(
      canvas: canvas,
      center: center,
      radius: innerRingR,
      dotCount: 16,
      rotationRad: fullTurn,
      dotRadius: 1.4 + (0.4 * flareValue),
      color: AppColors.goldAccent.withValues(
        alpha: (0.46 + (0.28 * flareValue)).clamp(0.0, 0.92),
      ),
    );
    _drawDottedOrbitRing(
      canvas: canvas,
      center: center,
      radius: outerRingR,
      dotCount: 22,
      rotationRad: -fullTurn * 0.75,
      dotRadius: 1.3 + (0.35 * flareValue),
      color: AppColors.moonLavender.withValues(
        alpha: (0.38 + (0.26 * flareValue)).clamp(0.0, 0.85),
      ),
    );

    // 3. Four orbiting gold/aqua/orchid/lavender 4-point sparkles.
    const List<Color> sparkleColors = <Color>[
      AppColors.goldAccent,
      AppColors.cosmicAqua,
      AppColors.orchidPink,
      AppColors.moonLavender,
    ];
    const List<double> baseAngles = <double>[-0.78, 0.68, 2.35, -2.35];

    for (int i = 0; i < sparkleColors.length; i++) {
      final double orbitRadius = i.isEven ? outerRingR : innerRingR;
      final double direction = i.isEven ? 1.0 : -1.0;
      final double angle = baseAngles[i] + (direction * fullTurn);
      final double bob = math.sin(fullTurn + (i * 1.57)) * 3.0;
      final double twinkle =
          0.62 + (0.38 * (0.5 + 0.5 * math.sin((fullTurn * 2) + (i * 1.2))));

      final Offset pos = Offset(
        center.dx + (orbitRadius * math.cos(angle)),
        center.dy + (orbitRadius * math.sin(angle)) + bob,
      );
      final double arm = (5.0 + (i.isEven ? 1.2 : 0.4)) *
          twinkle *
          (1.0 + (0.24 * flareValue));
      final Color color = sparkleColors[i];

      // Subtle glow behind each sparkle.
      canvas.drawCircle(
        pos,
        arm * 1.15,
        Paint()
          ..color = color.withValues(
            alpha: (0.22 + (0.20 * flareValue)).clamp(0.0, 0.55),
          ),
      );

      _drawFourPointSparkle(
        canvas,
        pos,
        arm,
        Paint()
          ..color = color.withValues(
            alpha: (0.82 * twinkle + (0.18 * flareValue)).clamp(0.0, 1.0),
          ),
      );
    }
  }

  void _drawDottedOrbitRing({
    required Canvas canvas,
    required Offset center,
    required double radius,
    required int dotCount,
    required double rotationRad,
    required double dotRadius,
    required Color color,
  }) {
    final Paint paint = Paint()..color = color;
    final double step = (math.pi * 2) / dotCount;
    for (int i = 0; i < dotCount; i++) {
      final double angle = rotationRad + (i * step);
      final Offset pos = Offset(
        center.dx + (radius * math.cos(angle)),
        center.dy + (radius * math.sin(angle)),
      );
      canvas.drawCircle(pos, dotRadius, paint);
    }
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
  bool shouldRepaint(covariant _QuickActionsCosmicAuraPainter oldDelegate) {
    return oldDelegate.ambient != ambient || oldDelegate.flare != flare;
  }
}

class _ShortcutCard extends StatefulWidget {
  const _ShortcutCard({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.iconColor,
    required this.textColor,
    required this.icon,
    required this.onTap,
    this.onHighlightChanged,
  });

  final String label;
  final Color backgroundColor;
  final Color iconColor;
  final Color textColor;
  final IconData icon;
  final VoidCallback onTap;
  final ValueChanged<bool>? onHighlightChanged;

  @override
  State<_ShortcutCard> createState() => _ShortcutCardState();
}

class _ShortcutCardState extends State<_ShortcutCard> {
  bool _isPressed = false;

  void _setPressed(bool pressed) {
    if (_isPressed != pressed) {
      setState(() => _isPressed = pressed);
    }
    widget.onHighlightChanged?.call(pressed);
  }

  @override
  Widget build(BuildContext context) {
    final BorderRadius radius = BorderRadius.circular(AppSpacing.radiusInput);

    return AnimatedScale(
      scale: _isPressed ? 0.97 : 1.0,
      duration: const Duration(milliseconds: 100),
      curve: Curves.easeOutCubic,
      child: Material(
        color: widget.backgroundColor,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: _setPressed,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: AppColors.cardSurface,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(widget.icon, color: widget.iconColor, size: 21),
                ),
                const SizedBox(height: 12),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: widget.textColor,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
