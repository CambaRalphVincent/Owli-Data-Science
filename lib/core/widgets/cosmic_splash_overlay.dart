import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'cosmic_background.dart';
import 'cosmic_motion.dart';
import 'owli_mascot_badge.dart';

/// Crisp Cosmic Purple animated launch intro overlaid above the app's root
/// [child] from frame 1 over `#2B1760` while Flutter renders its initial view.
///
/// Plays a finite `1150ms` sequence (Owli mascot spring-in -> cosmic glow,
/// orbital rings & `"Owli"` wordmark fade-up -> smooth scale-fade reveal) and
/// then completely unmounts itself from the widget tree so zero overhead or
/// hit-test blocking remains. Enabled on real devices/emulators and skipped in
/// `TestWidgetsFlutterBinding` unless [enabled] is explicitly `true`.
class CosmicSplashOverlay extends StatefulWidget {
  const CosmicSplashOverlay({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 1150),
    this.enabled,
    this.onCompleted,
  });

  final Widget child;
  final Duration duration;

  /// Optional override controlling whether the splash intro plays. Defaults to
  /// `true` on real devices/emulators and `false` inside widget tests.
  final bool? enabled;
  final VoidCallback? onCompleted;

  @override
  State<CosmicSplashOverlay> createState() => _CosmicSplashOverlayState();
}

class _CosmicSplashOverlayState extends State<CosmicSplashOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _mascotScale;
  late final Animation<double> _mascotOpacity;
  late final Animation<double> _titleOpacity;
  late final Animation<double> _titleOffsetY;
  late final Animation<double> _overlayOpacity;
  late final Animation<double> _overlayScale;

  bool _dismissed = false;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    final bool shouldEnable = widget.enabled ?? !isRunningInFlutterTest;
    _dismissed = !shouldEnable;

    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    _mascotScale = Tween<double>(begin: 0.72, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.44, curve: Curves.easeOutBack),
      ),
    );
    _mascotOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 0.28, curve: Curves.easeOut),
      ),
    );
    _titleOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.22, 0.56, curve: Curves.easeOutCubic),
      ),
    );
    _titleOffsetY = Tween<double>(begin: 14.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.22, 0.56, curve: Curves.easeOutCubic),
      ),
    );
    _overlayOpacity = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.76, 1.0, curve: Curves.easeInCubic),
      ),
    );
    _overlayScale = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.76, 1.0, curve: Curves.easeInOutCubic),
      ),
    );

    _controller.addStatusListener((AnimationStatus status) {
      if (status == AnimationStatus.completed && mounted && !_dismissed) {
        setState(() => _dismissed = true);
        widget.onCompleted?.call();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started || _dismissed) return;
    _started = true;

    final bool reduceMotion =
        MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduceMotion) {
      _dismissed = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onCompleted?.call();
      });
      return;
    }

    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_dismissed) {
      return widget.child;
    }

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        widget.child,
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (BuildContext context, Widget? _) {
              final double opacity = _overlayOpacity.value.clamp(0.0, 1.0);
              return IgnorePointer(
                ignoring: opacity < 0.2,
                child: Opacity(
                  opacity: opacity,
                  child: Transform.scale(
                    scale: _overlayScale.value,
                    child: Material(
                      key: const ValueKey('cosmic_splash_overlay'),
                      color: AppColors.cosmicGradientBottom,
                      child: CosmicBackground(
                        showMoon: true,
                        showConstellations: true,
                        enableAmbientMotion: false,
                        child: Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Opacity(
                                opacity: _mascotOpacity.value.clamp(0.0, 1.0),
                                child: Transform.scale(
                                  scale: _mascotScale.value,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: <Widget>[
                                      Container(
                                        width: 170,
                                        height: 170,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          gradient: RadialGradient(
                                            colors: <Color>[
                                              AppColors.primaryPurple
                                                  .withValues(alpha: 0.42),
                                              AppColors.goldAccent
                                                  .withValues(alpha: 0.14),
                                              Colors.transparent,
                                            ],
                                            stops: const <double>[
                                              0.0,
                                              0.52,
                                              1.0,
                                            ],
                                          ),
                                        ),
                                      ),
                                      const OwliMascotBadge(
                                        size: 96,
                                        showOrbits: true,
                                        enableAmbientMotion: false,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              Opacity(
                                opacity: _titleOpacity.value.clamp(0.0, 1.0),
                                child: Transform.translate(
                                  offset: Offset(0, _titleOffsetY.value),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Text(
                                        'Owli',
                                        style: AppTypography.display(
                                          color: Colors.white,
                                        ).copyWith(fontSize: 34),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'Study smarter under the stars',
                                        style: AppTypography.screenSubtitle(
                                          color: AppColors.moonLavender,
                                        ),
                                      ),
                                      const SizedBox(height: 18),
                                      Container(
                                        width: 44,
                                        height: 4,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            999,
                                          ),
                                          gradient: const LinearGradient(
                                            colors: <Color>[
                                              AppColors.primaryPurpleLight,
                                              AppColors.goldAccent,
                                            ],
                                          ),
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
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
