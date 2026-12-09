import 'dart:async';
import 'dart:math' as math;

import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/services/owli_sound_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/cosmic_widgets.dart';
import '../../domain/models/flashcard.dart';
import '../../domain/models/study_progress.dart';
import '../../domain/services/study_session_controller.dart';

enum _SessionSaveState { idle, saving, saved, failed }

/// Cosmic Purple Study Session screen with 3D card flip, swipe rating,
/// and session summary.
class StudySessionScreen extends StatefulWidget {
  final String deckTitle;
  final StudySessionController session;

  final FutureOr<void> Function(Map<String, StudyResult> results)?
  onSessionCompleted;

  const StudySessionScreen({
    super.key,
    required this.deckTitle,
    required this.session,
    this.onSessionCompleted,
  });

  @override
  State<StudySessionScreen> createState() => _StudySessionScreenState();
}

class _StudySessionScreenState extends State<StudySessionScreen>
    with TickerProviderStateMixin {
  final ScrollController _scrollController = ScrollController();
  _SessionSaveState _saveState = _SessionSaveState.idle;
  String? _saveErrorMessage;

  static const double _swipeRateThreshold = 95.0;
  static const Duration _ambientFloatPeriod = Duration(milliseconds: 2800);
  static const Color _stillLearningAuraGold = Color(0xFFF59E0B);

  late final AnimationController _swipeResetController;
  late final AnimationController _flipReactionController;
  late final Animation<double> _flipScale;
  late final Animation<double> _flipNodY;

  late final AnimationController _ratingReactionController;
  late final Animation<double> _gotItHopY;
  late final Animation<double> _gotItScale;
  late final Animation<double> _stillLearningTiltRad;

  AnimationController? _ambientFloatController;
  StudyResult? _lastRatingReaction;
  Animation<double>? _swipeResetAnimation;
  double _dragOffsetX = 0.0;

  bool get _canLeaveSession =>
      _saveState != _SessionSaveState.saving &&
      _saveState != _SessionSaveState.failed;

  StudySessionController get session => widget.session;

  @override
  void initState() {
    super.initState();
    _swipeResetController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() {
      final Animation<double>? anim = _swipeResetAnimation;
      if (anim != null && mounted) {
        setState(() {
          _dragOffsetX = anim.value;
        });
      }
    });

    _flipReactionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    );
    _flipScale = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: 1.0,
          end: 1.07,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 48,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: 1.07,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 52,
      ),
    ]).animate(_flipReactionController);
    _flipNodY = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: 0.0,
          end: -3.0,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 48,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: -3.0,
          end: 0.0,
        ).chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 52,
      ),
    ]).animate(_flipReactionController);

    _ratingReactionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
    );
    _gotItHopY = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: 0.0,
          end: -10.0,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 45,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: -10.0,
          end: 0.0,
        ).chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 55,
      ),
    ]).animate(_ratingReactionController);
    _gotItScale = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: 1.0,
          end: 1.10,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 45,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: 1.10,
          end: 1.0,
        ).chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 55,
      ),
    ]).animate(_ratingReactionController);

    const double nodRad = 6.0 * math.pi / 180.0;
    _stillLearningTiltRad = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: 0.0,
          end: -nodRad,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 30,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: -nodRad,
          end: nodRad,
        ).chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 40,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: nodRad,
          end: 0.0,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 30,
      ),
    ]).animate(_ratingReactionController);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAmbientFloat();
  }

  void _syncAmbientFloat() {
    final bool allowAmbient = shouldRunCosmicAmbientMotion(context);
    if (allowAmbient) {
      _ambientFloatController ??= AnimationController(
        vsync: this,
        duration: _ambientFloatPeriod,
      );
      if (!_ambientFloatController!.isAnimating) {
        _ambientFloatController!.value = cosmicAmbientPhase(
          _ambientFloatPeriod,
        );
        _ambientFloatController!.repeat();
      }
    } else {
      _ambientFloatController?.stop(canceled: false);
    }
  }

  @override
  void dispose() {
    _ambientFloatController?.dispose();
    _ratingReactionController.dispose();
    _flipReactionController.dispose();
    _swipeResetController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _resetSwipeOffsetImmediate() {
    _swipeResetController.stop();
    _swipeResetAnimation = null;
    _dragOffsetX = 0.0;
  }

  void _springCardBackToCenter() {
    if (_dragOffsetX == 0.0) return;
    _swipeResetController.stop();
    _swipeResetAnimation = Tween<double>(
      begin: _dragOffsetX,
      end: 0.0,
    ).animate(
      CurvedAnimation(
        parent: _swipeResetController,
        curve: Curves.easeOutBack,
      ),
    );
    _swipeResetController.forward(from: 0.0);
  }

  void _scrollToTop() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  void _toggleAnswer() {
    if (session.isCompleted) {
      return;
    }

    setState(() {
      _resetSwipeOffsetImmediate();
      session.toggleAnswer();
    });
    _flipReactionController.forward(from: 0.0);
    unawaited(OwliSoundService.instance.playFlip());
  }

  void _rateCard(String cardId, StudyResult result) {
    if (session.isCompleted ||
        !session.isAnswerVisible ||
        session.currentCard?.id != cardId) {
      return;
    }

    setState(() {
      _resetSwipeOffsetImmediate();
      _lastRatingReaction = result;
      session.rateCurrentCard(cardId: cardId, result: result);
    });
    _ratingReactionController.forward(from: 0.0);

    _scrollToTop();

    if (session.isCompleted) {
      unawaited(OwliSoundService.instance.playDeckComplete());
      unawaited(_saveCompletedSession());
    } else if (result == StudyResult.gotIt) {
      unawaited(OwliSoundService.instance.playGotIt());
    }
  }

  Future<void> _saveCompletedSession() async {
    if (!mounted ||
        !session.isCompleted ||
        _saveState == _SessionSaveState.saving ||
        _saveState == _SessionSaveState.saved) {
      return;
    }

    final FutureOr<void> Function(Map<String, StudyResult>)? callback =
        widget.onSessionCompleted;

    // Standalone practice sessions have no persistence callback.
    if (callback == null) {
      setState(() {
        _saveState = _SessionSaveState.saved;
      });
      return;
    }

    final Map<String, StudyResult> results =
        Map<String, StudyResult>.unmodifiable(session.results);

    setState(() {
      _saveState = _SessionSaveState.saving;
      _saveErrorMessage = null;
    });

    try {
      await Future<void>.sync(() => callback(results));

      if (!mounted) {
        return;
      }

      setState(() {
        _saveState = _SessionSaveState.saved;
      });
    } catch (error, stackTrace) {
      debugPrint('Study session save failed: $error');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) {
        return;
      }

      setState(() {
        _saveErrorMessage = _describeSaveError(error);
        _saveState = _SessionSaveState.failed;
      });
    }
  }

  String _describeSaveError(Object error) {
    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          return 'Firebase denied this save. Confirm your email is verified, ';
        case 'unauthenticated':
          return 'Your sign-in expired. Sign in again, then retry.';
        case 'unavailable':
        case 'deadline-exceeded':
          return 'Firebase could not be reached. Check your connection and retry.';
        case 'failed-precondition':
          return 'Firebase needs a database setup change before this can be saved. '
              'Check the app logs for details.';
        default:
          return error.message ?? 'Firebase could not save these results.';
      }
    }
    if (error is StateError || error is ArgumentError || error is FormatException) {
      return error.toString();
    }
    return 'The save failed (${error.runtimeType}). Check the app logs and retry.';
  }

  void _restartSession() {
    if (_saveState != _SessionSaveState.saved) {
      return;
    }

    setState(() {
      _resetSwipeOffsetImmediate();
      _lastRatingReaction = null;
      _flipReactionController.value = 0.0;
      _ratingReactionController.value = 0.0;
      session.restart();
      _saveState = _SessionSaveState.idle;
    });

    _scrollToTop();
  }

  @override
  Widget build(BuildContext context) {
    final Flashcard? card = session.currentCard;

    return PopScope<void>(
      canPop: _canLeaveSession,
      child: CosmicBackground(
        showConstellations: card != null,
        showMoon: card != null,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: card != null
                ? _buildActiveSession(card)
                : _buildCompletionBody(),
          ),
        ),
      ),
    );
  }

  Widget _buildActiveSession(Flashcard card) {
    final bool isAnswerVisible = session.isAnswerVisible;

    return ListView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      children: <Widget>[
        Row(
          children: <Widget>[
            IconButton(
              key: const ValueKey('study_close_button'),
              tooltip: 'Back',
              onPressed: _canLeaveSession
                  ? () => Navigator.of(context).maybePop()
                  : null,
              style: IconButton.styleFrom(
                backgroundColor: AppColors.cardSurface,
                foregroundColor: AppColors.deepPlum,
                fixedSize: const Size(44, 44),
                padding: EdgeInsets.zero,
              ),
              icon: const Icon(Icons.close_rounded, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                widget.deckTitle,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              '${session.currentCardNumber} of ${session.totalCards}',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.92),
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        _GlowingCosmicProgressBar(value: session.progress),

        const SizedBox(height: 6),

        Center(child: _buildStudyCoachOwli(isAnswerVisible: isAnswerVisible)),

        const SizedBox(height: 8),

        _buildFlashcardSurface(card: card, isAnswerVisible: isAnswerVisible),

        const SizedBox(height: 24),

        if (!isAnswerVisible)
          FilledButton(
            key: const ValueKey('toggle_answer_button'),
            onPressed: _toggleAnswer,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.cardSurface,
              foregroundColor: AppColors.deepPlum,
              minimumSize: const Size.fromHeight(56),
              shape: const StadiumBorder(),
              elevation: 4,
              shadowColor: AppColors.cosmicGradientBottom.withValues(
                alpha: 0.3,
              ),
            ),
            child: const Text(
              'Reveal Answer',
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
            ),
          )
        else ...<Widget>[
          const Text(
            'How did you do?',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  key: const ValueKey('still_learning_button'),
                  onPressed: () =>
                      _rateCard(card.id, StudyResult.stillLearning),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: AppColors.warmCream,
                    foregroundColor: AppColors.warmCreamForeground,
                    side: BorderSide.none,
                    minimumSize: const Size(0, 56),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'Still Learning',
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton(
                  key: const ValueKey('got_it_button'),
                  onPressed: () => _rateCard(card.id, StudyResult.gotIt),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.cardSurface,
                    foregroundColor: AppColors.deepPlum,
                    minimumSize: const Size(0, 56),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: AppColors.positiveMint.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          size: 16,
                          color: AppColors.positiveMint,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Got It',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildStudyCoachOwli({required bool isAnswerVisible}) {
    final double dragRatio = isAnswerVisible
        ? (_dragOffsetX / _swipeRateThreshold).clamp(-1.0, 1.0)
        : 0.0;
    final double peekTiltTurns = dragRatio * (7.0 / 360.0);
    final Color? dragAuraColor = !isAnswerVisible
        ? null
        : (_dragOffsetX > 8.0
              ? AppColors.positiveMint
              : (_dragOffsetX < -8.0 ? _stillLearningAuraGold : null));

    final Listenable reactionListenable = Listenable.merge(<Listenable?>[
      _flipReactionController,
      _ratingReactionController,
      _ambientFloatController,
    ]);

    return SizedBox(
      width: 112,
      height: 112,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: <Widget>[
          AnimatedContainer(
            key: const ValueKey('study_owli_drag_aura'),
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color:
                  dragAuraColor?.withValues(alpha: 0.24) ?? Colors.transparent,
              boxShadow: dragAuraColor == null
                  ? const <BoxShadow>[]
                  : <BoxShadow>[
                      BoxShadow(
                        color: dragAuraColor.withValues(alpha: 0.46),
                        blurRadius: 24,
                        spreadRadius: 4,
                      ),
                    ],
            ),
          ),
          AnimatedRotation(
            key: const ValueKey('study_owli_drag_tilt'),
            turns: peekTiltTurns,
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            child: AnimatedBuilder(
              animation: reactionListenable,
              child: const OwliMascotBadge(size: 76, showOrbits: true),
              builder: (BuildContext context, Widget? mascot) {
                final double floatY = _ambientFloatController != null &&
                        _ambientFloatController!.isAnimating
                    ? math.sin(
                          _ambientFloatController!.value * math.pi * 2,
                        ) *
                        3.5
                    : 0.0;
                final bool isGotItReaction =
                    _lastRatingReaction == StudyResult.gotIt;
                final bool isStillLearningReaction =
                    _lastRatingReaction == StudyResult.stillLearning;

                final double ratingY = isGotItReaction ? _gotItHopY.value : 0.0;
                final double ratingScale = isGotItReaction
                    ? _gotItScale.value
                    : 1.0;
                final double ratingTiltRad = isStillLearningReaction
                    ? _stillLearningTiltRad.value
                    : 0.0;

                final double totalOffsetY = floatY + _flipNodY.value + ratingY;
                final double totalScale = _flipScale.value * ratingScale;

                return Transform.translate(
                  key: const ValueKey('study_owli_reaction_transform'),
                  offset: Offset(0, totalOffsetY),
                  child: Transform.rotate(
                    key: const ValueKey('study_owli_rating_tilt'),
                    angle: ratingTiltRad,
                    child: Transform.scale(
                      key: const ValueKey('study_owli_reaction_scale'),
                      scale: totalScale,
                      child: mascot,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFlashcardSurface({
    required Flashcard card,
    required bool isAnswerVisible,
  }) {
    final ValueKey<String> currentFaceKey = ValueKey<String>(
      '${card.id}_${isAnswerVisible ? 'back' : 'front'}',
    );
    final double flipDirection = isAnswerVisible ? 1.0 : -1.0;

    final double normalizedDrag =
        (_dragOffsetX / _swipeRateThreshold).clamp(-1.5, 1.5);
    final double swipeTilt = (normalizedDrag * 0.11).clamp(-0.18, 0.18);
    final double swipeStrength =
        (_dragOffsetX.abs() / _swipeRateThreshold).clamp(0.0, 1.0);
    final bool draggingGotIt = isAnswerVisible && _dragOffsetX > 8.0;
    final bool draggingStillLearning = isAnswerVisible && _dragOffsetX < -8.0;

    final Widget switcher = AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      reverseDuration: const Duration(milliseconds: 320),
      switchInCurve: Curves.easeInOutCubic,
      switchOutCurve: Curves.easeInOutCubic,
      transitionBuilder: (Widget child, Animation<double> animation) {
        final bool isIncoming = child.key == currentFaceKey;

        return AnimatedBuilder(
          animation: animation,
          child: child,
          builder: (BuildContext context, Widget? faceChild) {
            final double value = animation.value;
            // Hide each face past the 90° midpoint so neither side ever
            // mirrors its text.
            if (value < 0.5) {
              return const SizedBox.shrink();
            }

            final double halfTurnAngle = (1.0 - value) * math.pi;
            final double signedAngle = isIncoming
                ? flipDirection * halfTurnAngle
                : -flipDirection * halfTurnAngle;

            final Matrix4 matrix = Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateY(signedAngle);

            return Transform(
              alignment: Alignment.center,
              transform: matrix,
              child: faceChild,
            );
          },
        );
      },
      layoutBuilder: (Widget? currentChild, List<Widget> previousChildren) {
        return Stack(
          alignment: Alignment.center,
          children: <Widget>[
            ...previousChildren,
            ?currentChild,
          ],
        );
      },
      child: _buildFlashcardFace(
        key: currentFaceKey,
        card: card,
        isAnswerVisible: isAnswerVisible,
        draggingGotIt: draggingGotIt,
        draggingStillLearning: draggingStillLearning,
        swipeStrength: swipeStrength,
      ),
    );

    final Widget interactiveCard = GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: isAnswerVisible
          ? (_) {
              _swipeResetController.stop();
              _swipeResetAnimation = null;
            }
          : null,
      onHorizontalDragUpdate: isAnswerVisible
          ? (DragUpdateDetails details) {
              setState(() {
                _dragOffsetX += details.delta.dx;
              });
            }
          : null,
      onHorizontalDragEnd: isAnswerVisible
          ? (_) {
              if (_dragOffsetX > _swipeRateThreshold) {
                _rateCard(card.id, StudyResult.gotIt);
              } else if (_dragOffsetX < -_swipeRateThreshold) {
                _rateCard(card.id, StudyResult.stillLearning);
              } else {
                _springCardBackToCenter();
              }
            }
          : null,
      onHorizontalDragCancel: isAnswerVisible ? _springCardBackToCenter : null,
      child: Transform.translate(
        offset: isAnswerVisible
            ? Offset(_dragOffsetX, _dragOffsetX.abs() * 0.05)
            : Offset.zero,
        child: Transform.rotate(
          angle: isAnswerVisible ? swipeTilt : 0.0,
          child: switcher,
        ),
      ),
    );

    return KeyedSubtree(
      key: const ValueKey('study_flashcard'),
      child: interactiveCard,
    );
  }

  Widget _buildFlashcardFace({
    required Key key,
    required Flashcard card,
    required bool isAnswerVisible,
    required bool draggingGotIt,
    required bool draggingStillLearning,
    required double swipeStrength,
  }) {
    final BorderRadius radius = BorderRadius.circular(AppSpacing.radiusCard);
    final Color? glowColor = draggingGotIt
        ? AppColors.positiveMint
        : (draggingStillLearning ? AppColors.goldAccent : null);

    return DecoratedBox(
      key: key,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: isAnswerVisible
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[Color(0xFF7C2AE8), Color(0xFF9333EA)],
              )
            : null,
        color: isAnswerVisible ? null : AppColors.cardSurface,
        border: isAnswerVisible
            ? Border.all(
                color: glowColor != null
                    ? Color.lerp(Colors.white, glowColor, swipeStrength * 0.85)!
                    : Colors.white,
                width: glowColor != null ? 2.8 : 2.2,
              )
            : null,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.cosmicGradientBottom.withValues(alpha: 0.32),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
          if (glowColor != null)
            BoxShadow(
              color: glowColor.withValues(alpha: 0.42 * swipeStrength),
              blurRadius: 28,
              spreadRadius: 2,
            ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: radius,
          onTap: _toggleAnswer,
          child: Stack(
            children: <Widget>[
              ConstrainedBox(
                constraints: const BoxConstraints(
                  minWidth: double.infinity,
                  minHeight: 350,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 26,
                    vertical: 30,
                  ),
                  child: isAnswerVisible
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.cardSurface,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusPill,
                                ),
                              ),
                              child: const Text(
                                'BACK',
                                style: TextStyle(
                                  color: AppColors.primaryPurple,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                            const SizedBox(height: 22),
                            Text(
                              card.front,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.92),
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                height: 1.35,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Container(
                              width: 56,
                              height: 3.5,
                              decoration: BoxDecoration(
                                color: AppColors.goldAccent,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusPill,
                                ),
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              card.back,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.w800,
                                height: 1.25,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 36),
                            Text(
                              'Flip back to question',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.88),
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.softLavender,
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusPill,
                                ),
                              ),
                              child: const Text(
                                'FRONT',
                                style: TextStyle(
                                  color: AppColors.primaryPurple,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ),
                            const SizedBox(height: 34),
                            Text(
                              card.front,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.deepPlum,
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                height: 1.25,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 44),
                            const Text(
                              'Tap card to reveal answer',
                              style: TextStyle(
                                color: AppColors.mutedPlum,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              if (draggingGotIt)
                Positioned(
                  left: 16,
                  top: 16,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: swipeStrength,
                      child: _SwipeDecisionBadge(
                        key: const ValueKey('swipe_got_it_badge'),
                        label: 'Got It',
                        icon: Icons.check_rounded,
                        backgroundColor: AppColors.cardSurface,
                        accentColor: AppColors.positiveMint,
                        textColor: AppColors.deepPlum,
                      ),
                    ),
                  ),
                ),
              if (draggingStillLearning)
                Positioned(
                  right: 16,
                  top: 16,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: swipeStrength,
                      child: _SwipeDecisionBadge(
                        key: const ValueKey('swipe_still_learning_badge'),
                        label: 'Still Learning',
                        icon: Icons.refresh_rounded,
                        backgroundColor: AppColors.warmCream,
                        accentColor: AppColors.warmCreamForeground,
                        textColor: AppColors.warmCreamForeground,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCompletionBody() {
    if (_saveState == _SessionSaveState.saving) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _buildSavingState(),
        ),
      );
    }

    if (_saveState == _SessionSaveState.failed) {
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: _buildSaveErrorState(),
        ),
      );
    }

    final int recallPercent = session.recallPercentage.round().clamp(0, 100);

    return ListView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
      children: <Widget>[
        const _SessionCelebrationBanner(),
        const SizedBox(height: 8),

        const Text(
          'Session Complete!',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white,
            fontSize: 30,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Great work. You finished ${widget.deckTitle}.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.88),
            fontSize: 14.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 22),

        CosmicCard(
          showBackPlate: true,
          enableShimmer: true,
          padding: const EdgeInsets.fromLTRB(18, 26, 18, 22),
          child: Column(
            children: <Widget>[
              _SessionMasteryRing(percent: recallPercent, size: 132),
              const SizedBox(height: 24),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _CompletionStatTile(
                      value: '${session.reviewedCards}',
                      label: 'Reviewed',
                      backgroundColor: AppColors.softLavender,
                      valueColor: AppColors.deepPlum,
                      labelColor: AppColors.primaryPurple,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _CompletionStatTile(
                      value: '${session.gotItCount}',
                      label: 'Got It',
                      backgroundColor: AppColors.primaryPurple,
                      valueColor: Colors.white,
                      labelColor: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _CompletionStatTile(
                      value: '${session.stillLearningCount}',
                      label: 'Still Learning',
                      backgroundColor: AppColors.warmCream,
                      valueColor: AppColors.warmCreamForeground,
                      labelColor: AppColors.warmCreamForeground,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 22),

        FilledButton(
          key: const ValueKey('study_again_button'),
          onPressed: _restartSession,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.cardSurface,
            foregroundColor: AppColors.deepPlum,
            minimumSize: const Size.fromHeight(54),
            shape: const StadiumBorder(),
          ),
          child: const Text(
            'Study Again',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
        ),
        const SizedBox(height: 12),

        OutlinedButton(
          key: const ValueKey('finish_study_button'),
          onPressed: () {
            Navigator.of(context).maybePop();
          },
          style: OutlinedButton.styleFrom(
            backgroundColor: Colors.white.withValues(alpha: 0.14),
            foregroundColor: Colors.white,
            side: BorderSide(color: Colors.white.withValues(alpha: 0.45)),
            minimumSize: const Size.fromHeight(54),
            shape: const StadiumBorder(),
          ),
          child: const Text(
            'Back to Study Decks',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 8),

        Center(
          child: TextButton(
            key: const ValueKey('view_deck_detail_button'),
            onPressed: () {
              Navigator.of(context).maybePop();
            },
            style: TextButton.styleFrom(
              foregroundColor: Colors.white.withValues(alpha: 0.94),
            ),
            child: const Text(
              'View Deck Detail',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSavingState() {
    return CosmicCard(
      key: const ValueKey('session_saving_state'),
      showBackPlate: true,
      padding: const EdgeInsets.all(28),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          CircularProgressIndicator(color: AppColors.primaryPurple),
          SizedBox(height: 22),
          Text(
            'Saving your results...',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.deepPlum,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          SizedBox(height: 10),
          Text(
            'Please keep this screen open while your progress is being saved.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.mutedPlum,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSaveErrorState() {
    return CosmicCard(
      key: const ValueKey('session_save_error'),
      showBackPlate: true,
      padding: const EdgeInsets.all(26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: AppColors.destructiveRed.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.error_outline_rounded,
              size: 32,
              color: AppColors.destructiveRed,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Unable to confirm saved results',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.deepPlum,
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _saveErrorMessage ??
                'Your answers are still available. Check your connection and retry.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.mutedPlum,
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const ValueKey('retry_session_save'),
              onPressed: () {
                unawaited(_saveCompletedSession());
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryPurple,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(50),
                shape: const StadiumBorder(),
              ),
              child: const Text(
                'Retry Save',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              key: const ValueKey('discard_session_results'),
              onPressed: () {
                Navigator.of(context).pop();
              },
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.deepPlum,
                side: const BorderSide(color: AppColors.lavenderBorder),
                minimumSize: const Size.fromHeight(48),
                shape: const StadiumBorder(),
              ),
              child: const Text(
                'Leave Without Retrying',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CompletionStatTile extends StatelessWidget {
  const _CompletionStatTile({
    required this.value,
    required this.label,
    required this.backgroundColor,
    required this.valueColor,
    required this.labelColor,
  });

  final String value;
  final String label;
  final Color backgroundColor;
  final Color valueColor;
  final Color labelColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            value,
            style: TextStyle(
              color: valueColor,
              fontSize: 26,
              fontWeight: FontWeight.w800,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                color: labelColor,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionMasteryRing extends StatelessWidget {
  const _SessionMasteryRing({required this.percent, this.size = 132});

  final int percent;
  final double size;

  @override
  Widget build(BuildContext context) {
    final double targetPercent = percent.clamp(0, 100).toDouble();

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: targetPercent),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (BuildContext context, double animatedPercent, Widget? _) {
        final double progress = (animatedPercent / 100.0).clamp(0.0, 1.0);
        final int displayedPercent = animatedPercent.round().clamp(0, 100);

        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              CustomPaint(
                size: Size.square(size),
                painter: _SessionMasteryRingPainter(progress: progress),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    '$displayedPercent%',
                    style: const TextStyle(
                      color: AppColors.deepPlum,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'got it',
                    style: TextStyle(
                      color: AppColors.mutedPlum,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SessionMasteryRingPainter extends CustomPainter {
  const _SessionMasteryRingPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const double strokeWidth = 15;
    final Rect arcRect = (Offset.zero & size).deflate(strokeWidth / 2);

    final Paint trackPaint = Paint()
      ..color = AppColors.softLavender
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawOval(arcRect, trackPaint);

    if (progress <= 0) return;

    const int segmentCount = 4;
    const double fullSweep = math.pi * 2;
    const double gapAngle = 0.44;
    const double segmentSweep = (fullSweep / segmentCount) - gapAngle;

    final double totalActiveAngle =
        progress.clamp(0.0, 1.0) * (segmentSweep * segmentCount);
    double remaining = totalActiveAngle;

    final Paint activePaint = Paint()
      ..color = AppColors.primaryPurple
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    for (int i = 0; i < segmentCount && remaining > 0; i++) {
      final double startAngle =
          -math.pi / 2 + (i * (fullSweep / segmentCount)) - (segmentSweep / 2);
      final double drawSweep = math.min(segmentSweep, remaining);
      canvas.drawArc(arcRect, startAngle, drawSweep, false, activePaint);
      remaining -= drawSweep;
    }
  }

  @override
  bool shouldRepaint(covariant _SessionMasteryRingPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}

class _SessionCelebrationBanner extends StatelessWidget {
  const _SessionCelebrationBanner();

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      child: const OwliMascotBadge(size: 96, showOrbits: true),
      builder: (BuildContext context, double t, Widget? mascot) {
        final double bounceT = (t / 0.65).clamp(0.0, 1.0);
        final double scale = 0.78 + (0.22 * Curves.easeOutBack.transform(bounceT));
        final double hopT = (t / 0.55).clamp(0.0, 1.0);
        final double hopOffsetY =
            -10.0 * math.sin(math.pi * hopT) * (1.0 - (0.25 * hopT));

        return SizedBox(
          height: 158,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _CelebrationConfettiPainter(progress: t),
                  ),
                ),
              ),
              Transform.translate(
                offset: Offset(0, hopOffsetY),
                child: Transform.scale(
                  scale: scale,
                  child: mascot,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CelebrationConfettiPainter extends CustomPainter {
  const _CelebrationConfettiPainter({this.progress = 1.0});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset origin = size.center(Offset.zero);
    final double t = progress.clamp(0.0, 1.0);
    final double burstT = Curves.easeOutCubic.transform(t);
    final double alpha = (t / 0.18).clamp(0.0, 1.0);

    final List<({Offset pos, Size rect, Color color, double tilt})> confetti =
        <({Offset pos, Size rect, Color color, double tilt})>[
          (
            pos: Offset(size.width * 0.24, size.height * 0.14),
            rect: const Size(7, 15),
            color: AppColors.cosmicAqua,
            tilt: -0.25,
          ),
          (
            pos: Offset(size.width * 0.08, size.height * 0.45),
            rect: const Size(8, 16),
            color: AppColors.goldAccent,
            tilt: -0.35,
          ),
          (
            pos: Offset(size.width * 0.07, size.height * 0.72),
            rect: const Size(9, 9),
            color: AppColors.cosmicAqua,
            tilt: 0.30,
          ),
          (
            pos: Offset(size.width * 0.14, size.height * 0.94),
            rect: const Size(7, 14),
            color: AppColors.orchidPink,
            tilt: -0.22,
          ),
          (
            pos: Offset(size.width * 0.74, size.height * 0.09),
            rect: const Size(7, 15),
            color: AppColors.goldAccent,
            tilt: 0.28,
          ),
          (
            pos: Offset(size.width * 0.67, size.height * 0.20),
            rect: const Size(10, 9),
            color: AppColors.orchidPink,
            tilt: -0.28,
          ),
          (
            pos: Offset(size.width * 0.93, size.height * 0.34),
            rect: const Size(10, 9),
            color: AppColors.goldAccent,
            tilt: 0.35,
          ),
          (
            pos: Offset(size.width * 0.92, size.height * 0.56),
            rect: const Size(8, 16),
            color: AppColors.orchidPink,
            tilt: 0.22,
          ),
          (
            pos: Offset(size.width * 0.90, size.height * 0.92),
            rect: const Size(7, 14),
            color: AppColors.cosmicAqua,
            tilt: -0.30,
          ),
        ];

    for (final item in confetti) {
      final Offset burstPos = Offset.lerp(
        Offset.lerp(origin, item.pos, 0.22)!,
        item.pos,
        burstT,
      )!;
      final Offset driftedPos = Offset(burstPos.dx, burstPos.dy + (4.0 * t));

      canvas.save();
      canvas.translate(driftedPos.dx, driftedPos.dy);
      canvas.rotate(item.tilt * (1.0 - (0.35 * t)));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset.zero,
            width: item.rect.width,
            height: item.rect.height,
          ),
          const Radius.circular(3.5),
        ),
        Paint()..color = item.color.withValues(alpha: alpha),
      );
      canvas.restore();
    }

    final List<Offset> sparkles = <Offset>[
      Offset(size.width * 0.15, size.height * 0.24),
      Offset(size.width * 0.85, size.height * 0.19),
      Offset(size.width * 0.18, size.height * 0.78),
      Offset(size.width * 0.82, size.height * 0.76),
    ];

    final double arm = 6.5 * (0.35 + (0.65 * burstT));
    final Paint sparklePaint = Paint()
      ..color = Colors.white.withValues(alpha: alpha);
    for (final Offset target in sparkles) {
      final Offset center = Offset.lerp(
        Offset.lerp(origin, target, 0.4)!,
        target,
        burstT,
      )!;
      final Path star = Path()
        ..moveTo(center.dx, center.dy - arm)
        ..quadraticBezierTo(center.dx, center.dy, center.dx + arm, center.dy)
        ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + arm)
        ..quadraticBezierTo(center.dx, center.dy, center.dx - arm, center.dy)
        ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - arm)
        ..close();
      canvas.drawPath(star, sparklePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CelebrationConfettiPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}

class _SwipeDecisionBadge extends StatelessWidget {
  const _SwipeDecisionBadge({
    super.key,
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.accentColor,
    required this.textColor,
  });

  final String label;
  final IconData icon;
  final Color backgroundColor;
  final Color accentColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: accentColor.withValues(alpha: 0.35),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: accentColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: textColor,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _GlowingCosmicProgressBar extends StatelessWidget {
  const _GlowingCosmicProgressBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final double clampedTarget = value.clamp(0.0, 1.0);

    return SizedBox(
      height: 16,
      child: Stack(
        alignment: Alignment.centerLeft,
        clipBehavior: Clip.none,
        children: <Widget>[
          // Preserves native LinearProgressIndicator semantics & test lookup.
          Positioned.fill(
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.0,
                child: LinearProgressIndicator(value: value),
              ),
            ),
          ),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(end: clampedTarget),
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            builder: (BuildContext context, double animatedValue, Widget? _) {
              final double progress = animatedValue.clamp(0.0, 1.0);
              return LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final double trackWidth = constraints.maxWidth;
                  final double fillWidth = progress <= 0.001
                      ? 0.0
                      : (trackWidth * progress).clamp(10.0, trackWidth);

                  return Stack(
                    alignment: Alignment.centerLeft,
                    clipBehavior: Clip.none,
                    children: <Widget>[
                      Container(
                        width: trackWidth,
                        height: 8,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusPill,
                          ),
                        ),
                      ),
                      if (fillWidth > 0)
                        Container(
                          width: fillWidth,
                          height: 8,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusPill,
                            ),
                            gradient: const LinearGradient(
                              colors: <Color>[
                                AppColors.goldAccent,
                                AppColors.orchidPink,
                              ],
                            ),
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: AppColors.orchidPink.withValues(
                                  alpha: 0.48,
                                ),
                                blurRadius: 10,
                                spreadRadius: 0.5,
                              ),
                            ],
                          ),
                        ),
                      if (fillWidth > 0)
                        Positioned(
                          left: (fillWidth - 8).clamp(0.0, trackWidth - 16),
                          child: IgnorePointer(
                            child: SizedBox(
                              width: 16,
                              height: 16,
                              child: CustomPaint(
                                painter: _ProgressSparkPainter(),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ProgressSparkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = size.center(Offset.zero);

    final Paint halo = Paint()
      ..shader = RadialGradient(
        colors: <Color>[
          Colors.white.withValues(alpha: 0.95),
          AppColors.goldAccent.withValues(alpha: 0.55),
          AppColors.orchidPink.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: size.width * 0.5));
    canvas.drawCircle(center, size.width * 0.5, halo);

    // 4-point star glint at the spark core.
    const double arm = 5.2;
    final Path glint = Path()
      ..moveTo(center.dx, center.dy - arm)
      ..quadraticBezierTo(center.dx, center.dy, center.dx + arm, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + arm)
      ..quadraticBezierTo(center.dx, center.dy, center.dx - arm, center.dy)
      ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - arm)
      ..close();
    canvas.drawPath(glint, Paint()..color = Colors.white);

    // Tiny trailing stardust flecks.
    canvas.drawCircle(
      Offset(center.dx - 5.5, center.dy - 3.0),
      1.2,
      Paint()..color = AppColors.goldAccent.withValues(alpha: 0.85),
    );
    canvas.drawCircle(
      Offset(center.dx - 4.5, center.dy + 3.4),
      1.0,
      Paint()..color = Colors.white.withValues(alpha: 0.78),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
