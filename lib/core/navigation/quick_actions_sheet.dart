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
  });

  /// Optional callback invoked when a shortcut is tapped. When omitted, the
  /// sheet pops with the selected [QuickActionType].
  final ValueChanged<QuickActionType>? onActionSelected;

  @override
  State<QuickActionsSheet> createState() => _QuickActionsSheetState();
}

class _QuickActionsSheetState extends State<QuickActionsSheet>
    with SingleTickerProviderStateMixin {
  static const double _badgeSize = 78;
  static const double _badgeOverlap = _badgeSize / 2;

  late final AnimationController _greetingController;
  late final Animation<double> _hopOffsetY;
  late final Animation<double> _wiggleAngleRad;

  QuickActionType? _pressedAction;

  @override
  void initState() {
    super.initState();
    _greetingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );

    _hopOffsetY = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 0.0, end: -13.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 38,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: -13.0, end: 2.0)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 34,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 2.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 28,
      ),
    ]).animate(_greetingController);

    const double degToRad = math.pi / 180.0;
    _wiggleAngleRad = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 0.0, end: -6.0 * degToRad)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 26,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: -6.0 * degToRad, end: 5.0 * degToRad)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 36,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 5.0 * degToRad, end: 0.0)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 38,
      ),
    ]).animate(_greetingController);

    _greetingController.forward();
  }

  @override
  void dispose() {
    _greetingController.dispose();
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
    } else if (_pressedAction == action) {
      setState(() => _pressedAction = null);
    }
  }

  double get _reactionTurns {
    return switch (_pressedAction) {
      QuickActionType.newNote => -5.0 / 360.0,
      QuickActionType.newDeck => 0.0,
      QuickActionType.newSubject => 5.0 / 360.0,
      null => 0.0,
    };
  }

  double get _reactionScale {
    return _pressedAction == QuickActionType.newDeck ? 1.06 : 1.0;
  }

  @override
  Widget build(BuildContext context) {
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
            AnimatedBuilder(
              animation: _greetingController,
              builder: (BuildContext context, Widget? child) {
                return Transform.translate(
                  offset: Offset(0, _hopOffsetY.value),
                  child: Transform.rotate(
                    angle: _wiggleAngleRad.value,
                    child: child,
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
    );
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
