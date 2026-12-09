import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../services/owli_sound_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// Opens Owli's Cosmic Purple **Sound & Haptics** settings bottom sheet.
Future<void> showSoundHapticsSettingsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0xFF140933).withValues(alpha: 0.76),
    builder: (BuildContext sheetContext) => const SoundHapticsSettingsSheet(),
  );
}

/// Cosmic Purple bottom sheet for configuring master Sound Effects, Haptic
/// Feedback, app-level Effects Volume, and per-category sound toggles with
/// tap-to-preview buttons.
class SoundHapticsSettingsSheet extends StatefulWidget {
  const SoundHapticsSettingsSheet({super.key});

  @override
  State<SoundHapticsSettingsSheet> createState() =>
      _SoundHapticsSettingsSheetState();
}

class _SoundHapticsSettingsSheetState extends State<SoundHapticsSettingsSheet> {
  String? _pulsingSoundKey;
  Timer? _pulseTimer;

  @override
  void dispose() {
    _pulseTimer?.cancel();
    super.dispose();
  }

  void _triggerPreview(String soundKey) {
    _pulseTimer?.cancel();
    setState(() {
      _pulsingSoundKey = soundKey;
    });
    unawaited(OwliSoundService.instance.previewSound(soundKey));
    _pulseTimer = Timer(const Duration(milliseconds: 260), () {
      if (!mounted) return;
      setState(() {
        if (_pulsingSoundKey == soundKey) {
          _pulsingSoundKey = null;
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final OwliSoundService service = OwliSoundService.instance;
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.88;

    return ListenableBuilder(
      listenable: service,
      builder: (BuildContext context, Widget? child) {
        final int volumePct = service.volumePercent;

        return ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFF2B1760),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              border: Border.all(
                color: const Color(0xFF9F5FF3).withValues(alpha: 0.75),
                width: 1.5,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: const Color(0xFF120630).withValues(alpha: 0.55),
                  blurRadius: 28,
                  offset: const Offset(0, -6),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const SizedBox(height: 10),
                  Center(
                    child: Container(
                      width: 44,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: AppColors.moonLavender.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 14, 10),
                    child: Row(
                      children: <Widget>[
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppColors.warmCream,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.goldAccent.withValues(
                                alpha: 0.85,
                              ),
                              width: 1.4,
                            ),
                          ),
                          child: const Icon(
                            Icons.graphic_eq_rounded,
                            color: AppColors.warmCreamForeground,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Sound & Haptics',
                                style: AppTypography.sectionTitle(
                                  color: Colors.white,
                                ).copyWith(fontSize: 19),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Customize Owli chimes, hoots & feedback',
                                style: AppTypography.caption(
                                  color: AppColors.moonLavender,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: const ValueKey('sound_sheet_close_button'),
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.close_rounded,
                            color: AppColors.moonLavender,
                          ),
                          tooltip: 'Close',
                        ),
                      ],
                    ),
                  ),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          _CosmicSheetSection(
                            child: Column(
                              children: <Widget>[
                                _MasterToggleRow(
                                  switchKey: const ValueKey(
                                    'sound_sheet_master_switch',
                                  ),
                                  icon: service.masterEnabled
                                      ? Icons.volume_up_rounded
                                      : Icons.volume_off_rounded,
                                  iconBg: AppColors.softLavender,
                                  iconColor: AppColors.cosmicViolet,
                                  title: 'Sound Effects',
                                  subtitle: service.masterEnabled
                                      ? 'All enabled audio cues active'
                                      : 'Audio muted across app & overlays',
                                  value: service.masterEnabled,
                                  onChanged: (bool next) async {
                                    await service.setMasterEnabled(next);
                                    if (next) {
                                      _triggerPreview(
                                        OwliSoundService.soundHoot,
                                      );
                                    }
                                  },
                                ),
                                Divider(
                                  height: 16,
                                  color: const Color(
                                    0xFF9F5FF3,
                                  ).withValues(alpha: 0.25),
                                ),
                                _MasterToggleRow(
                                  switchKey: const ValueKey(
                                    'sound_sheet_haptics_switch',
                                  ),
                                  icon: Icons.vibration_rounded,
                                  iconBg: AppColors.warmCream,
                                  iconColor: AppColors.warmCreamForeground,
                                  title: 'Haptic Feedback',
                                  subtitle: 'Subtle tactile taps on study actions',
                                  value: service.hapticsEnabled,
                                  onChanged: (bool next) {
                                    unawaited(service.setHapticsEnabled(next));
                                  },
                                ),
                                Divider(
                                  height: 16,
                                  color: const Color(
                                    0xFF9F5FF3,
                                  ).withValues(alpha: 0.25),
                                ),
                                Row(
                                  children: <Widget>[
                                    const Icon(
                                      Icons.tune_rounded,
                                      color: AppColors.goldAccent,
                                      size: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Effects Volume',
                                        style: AppTypography.cardTitle(
                                          color: Colors.white,
                                        ).copyWith(fontSize: 14.5),
                                      ),
                                    ),
                                    Container(
                                      key: const ValueKey(
                                        'sound_sheet_volume_badge',
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.warmCream,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        '$volumePct%',
                                        style: AppTypography.label(
                                          color: AppColors.warmCreamForeground,
                                        ).copyWith(fontSize: 12),
                                      ),
                                    ),
                                  ],
                                ),
                                SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    activeTrackColor: AppColors.goldAccent,
                                    inactiveTrackColor: Colors.white.withValues(
                                      alpha: 0.18,
                                    ),
                                    thumbColor: AppColors.warmCream,
                                    overlayColor: AppColors.goldAccent
                                        .withValues(alpha: 0.22),
                                    trackHeight: 4.5,
                                  ),
                                  child: Slider(
                                    key: const ValueKey(
                                      'sound_sheet_volume_slider',
                                    ),
                                    value: service.volume,
                                    min: 0.0,
                                    max: 1.0,
                                    divisions: 20,
                                    label: '$volumePct%',
                                    onChanged: (double value) {
                                      unawaited(service.setVolume(value));
                                    },
                                    onChangeEnd: (double value) async {
                                      await service.setVolume(value);
                                      if (value > 0.0) {
                                        _triggerPreview(
                                          OwliSoundService.soundPop,
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Padding(
                            padding: const EdgeInsets.only(left: 4, bottom: 8),
                            child: Text(
                              'SOUND CATEGORIES',
                              style: AppTypography.label(
                                color: AppColors.moonLavender.withValues(
                                  alpha: 0.85,
                                ),
                              ).copyWith(fontSize: 11.5, letterSpacing: 1.0),
                            ),
                          ),
                          AnimatedOpacity(
                            duration: const Duration(milliseconds: 180),
                            opacity: service.masterEnabled ? 1.0 : 0.65,
                            child: Column(
                              children: <Widget>[
                                _CategoryPreviewRow(
                                  switchKey: const ValueKey(
                                    'sound_cat_card_flip_switch',
                                  ),
                                  previewKey: const ValueKey(
                                    'sound_preview_flip',
                                  ),
                                  icon: Icons.flip_rounded,
                                  iconBg: AppColors.softLavender,
                                  iconColor: AppColors.cosmicViolet,
                                  title: 'Card Flip & Swipe',
                                  subtitle: 'Airy brush when flipping flashcards',
                                  value: service.cardFlipEnabled,
                                  isPulsing:
                                      _pulsingSoundKey ==
                                      OwliSoundService.soundFlip,
                                  onPreview: () => _triggerPreview(
                                    OwliSoundService.soundFlip,
                                  ),
                                  onChanged: (bool next) {
                                    unawaited(service.setCardFlipEnabled(next));
                                  },
                                ),
                                const SizedBox(height: 10),
                                _CategoryPreviewRow(
                                  switchKey: const ValueKey(
                                    'sound_cat_mastery_switch',
                                  ),
                                  previewKey: const ValueKey(
                                    'sound_preview_gotIt',
                                  ),
                                  icon: Icons.auto_awesome_rounded,
                                  iconBg: AppColors.warmCream,
                                  iconColor: AppColors.warmCreamForeground,
                                  title: 'Mastery & Deck Chimes',
                                  subtitle: 'Got It bell & deck complete sparkle',
                                  value: service.masteryEnabled,
                                  isPulsing:
                                      _pulsingSoundKey ==
                                      OwliSoundService.soundGotIt,
                                  onPreview: () => _triggerPreview(
                                    OwliSoundService.soundGotIt,
                                  ),
                                  secondaryPreviewChip: _SecondaryPreviewChip(
                                    key: const ValueKey(
                                      'sound_preview_deckComplete',
                                    ),
                                    label: 'Deck',
                                    isPulsing:
                                        _pulsingSoundKey ==
                                        OwliSoundService.soundDeckComplete,
                                    onTap: () => _triggerPreview(
                                      OwliSoundService.soundDeckComplete,
                                    ),
                                  ),
                                  onChanged: (bool next) {
                                    unawaited(service.setMasteryEnabled(next));
                                  },
                                ),
                                const SizedBox(height: 10),
                                _CategoryPreviewRow(
                                  switchKey: const ValueKey(
                                    'sound_cat_pomodoro_switch',
                                  ),
                                  previewKey: const ValueKey(
                                    'sound_preview_pomodoroDone',
                                  ),
                                  icon: Icons.notifications_active_rounded,
                                  iconBg: const Color(0xFFDEF7FA),
                                  iconColor: const Color(0xFF0E7490),
                                  title: 'Pomodoro Timer Bell',
                                  subtitle: 'Calm singing-bowl chime at 00:00',
                                  value: service.pomodoroEnabled,
                                  isPulsing:
                                      _pulsingSoundKey ==
                                      OwliSoundService.soundPomodoroDone,
                                  onPreview: () => _triggerPreview(
                                    OwliSoundService.soundPomodoroDone,
                                  ),
                                  onChanged: (bool next) {
                                    unawaited(service.setPomodoroEnabled(next));
                                  },
                                ),
                                const SizedBox(height: 10),
                                _CategoryPreviewRow(
                                  switchKey: const ValueKey(
                                    'sound_cat_mascot_switch',
                                  ),
                                  previewKey: const ValueKey(
                                    'sound_preview_hoot',
                                  ),
                                  icon: Icons.pets_rounded,
                                  iconBg: const Color(0xFFFCE7F3),
                                  iconColor: const Color(0xFF9D174D),
                                  title: 'Owli Hoot & Shield Nudges',
                                  subtitle: 'Cozy hoot on bubble & shield nudges',
                                  value: service.mascotEnabled,
                                  isPulsing:
                                      _pulsingSoundKey ==
                                      OwliSoundService.soundHoot,
                                  onPreview: () => _triggerPreview(
                                    OwliSoundService.soundHoot,
                                  ),
                                  onChanged: (bool next) {
                                    unawaited(service.setMascotEnabled(next));
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.warmCream.withValues(
                                alpha: 0.12,
                              ),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: AppColors.goldAccent.withValues(
                                  alpha: 0.45,
                                ),
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                const Icon(
                                  Icons.do_not_disturb_on_total_silence_rounded,
                                  color: AppColors.goldAccent,
                                  size: 18,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Automatically mutes when your phone is on Silent or Vibrate.',
                                    style: AppTypography.caption(
                                      color: AppColors.warmCream,
                                    ).copyWith(fontSize: 12.2),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CosmicSheetSection extends StatelessWidget {
  const _CosmicSheetSection({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 8),
      decoration: BoxDecoration(
        color: AppColors.darkSurfaceElevated.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF9F5FF3).withValues(alpha: 0.45),
        ),
      ),
      child: child,
    );
  }
}

class _MasterToggleRow extends StatelessWidget {
  const _MasterToggleRow({
    required this.switchKey,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final Key switchKey;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
          child: Icon(icon, color: iconColor, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                style: AppTypography.cardTitle(
                  color: Colors.white,
                ).copyWith(fontSize: 15),
              ),
              const SizedBox(height: 1),
              Text(
                subtitle,
                style: AppTypography.caption(color: AppColors.moonLavender),
              ),
            ],
          ),
        ),
        Switch.adaptive(
          key: switchKey,
          value: value,
          activeThumbColor: AppColors.warmCream,
          activeTrackColor: AppColors.primaryPurpleLight,
          inactiveThumbColor: AppColors.moonLavender,
          inactiveTrackColor: Colors.white.withValues(alpha: 0.16),
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _CategoryPreviewRow extends StatelessWidget {
  const _CategoryPreviewRow({
    required this.switchKey,
    required this.previewKey,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.isPulsing,
    required this.onPreview,
    required this.onChanged,
    this.secondaryPreviewChip,
  });

  final Key switchKey;
  final Key previewKey;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final bool value;
  final bool isPulsing;
  final VoidCallback onPreview;
  final ValueChanged<bool> onChanged;
  final Widget? secondaryPreviewChip;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
      decoration: BoxDecoration(
        color: AppColors.darkSurfaceElevated.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF9F5FF3).withValues(alpha: 0.42),
        ),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
            child: Icon(icon, color: iconColor, size: 19),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: AppTypography.cardTitle(
                    color: Colors.white,
                  ).copyWith(fontSize: 14.5),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTypography.caption(
                    color: AppColors.moonLavender,
                  ).copyWith(fontSize: 11.8),
                ),
                if (secondaryPreviewChip != null) ...<Widget>[
                  const SizedBox(height: 6),
                  secondaryPreviewChip!,
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          AnimatedScale(
            scale: isPulsing ? 1.18 : 1.0,
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutBack,
            child: Material(
              color: isPulsing
                  ? AppColors.goldAccent.withValues(alpha: 0.34)
                  : Colors.white.withValues(alpha: 0.12),
              shape: CircleBorder(
                side: BorderSide(
                  color: isPulsing
                      ? AppColors.goldAccent
                      : const Color(0xFF9F5FF3).withValues(alpha: 0.65),
                  width: 1.2,
                ),
              ),
              child: InkWell(
                key: previewKey,
                customBorder: const CircleBorder(),
                onTap: onPreview,
                child: const SizedBox(
                  width: 34,
                  height: 34,
                  child: Icon(
                    Icons.play_arrow_rounded,
                    color: AppColors.warmCream,
                    size: 20,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Switch.adaptive(
            key: switchKey,
            value: value,
            activeThumbColor: AppColors.warmCream,
            activeTrackColor: AppColors.primaryPurpleLight,
            inactiveThumbColor: AppColors.moonLavender,
            inactiveTrackColor: Colors.white.withValues(alpha: 0.16),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _SecondaryPreviewChip extends StatelessWidget {
  const _SecondaryPreviewChip({
    super.key,
    required this.label,
    required this.isPulsing,
    required this.onTap,
  });

  final String label;
  final bool isPulsing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: isPulsing ? 1.1 : 1.0,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutBack,
      child: Material(
        color: isPulsing
            ? AppColors.goldAccent.withValues(alpha: 0.32)
            : AppColors.warmCream.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: isPulsing
                    ? AppColors.goldAccent
                    : AppColors.goldAccent.withValues(alpha: 0.55),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(
                  Icons.play_arrow_rounded,
                  color: AppColors.warmCream,
                  size: 14,
                ),
                const SizedBox(width: 3),
                Text(
                  label,
                  style: AppTypography.label(
                    color: AppColors.warmCream,
                  ).copyWith(fontSize: 11.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
