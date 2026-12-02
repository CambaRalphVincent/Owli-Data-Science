import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/cosmic_widgets.dart';
import '../../domain/models/flashcard.dart';
import '../../domain/models/study_progress.dart';
import '../../domain/services/study_session_controller.dart';

enum _SessionSaveState { idle, saving, saved, failed }

/// Cosmic Purple Study Session screen matching `Deck_3.png` (front),
/// `Deck back OPtion 1_3.png` (back), and `Session_3.png` (completion).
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

class _StudySessionScreenState extends State<StudySessionScreen> {
  final ScrollController _scrollController = ScrollController();
  _SessionSaveState _saveState = _SessionSaveState.idle;

  bool get _canLeaveSession =>
      _saveState != _SessionSaveState.saving &&
      _saveState != _SessionSaveState.failed;

  StudySessionController get session => widget.session;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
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
      session.toggleAnswer();
    });
  }

  void _rateCard(String cardId, StudyResult result) {
    if (session.isCompleted ||
        !session.isAnswerVisible ||
        session.currentCard?.id != cardId) {
      return;
    }

    setState(() {
      session.rateCurrentCard(cardId: cardId, result: result);
    });

    _scrollToTop();

    if (session.isCompleted) {
      unawaited(_saveCompletedSession());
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
      debugPrint('Study session save failed: ${error.runtimeType}');
      debugPrintStack(stackTrace: stackTrace);

      if (!mounted) {
        return;
      }

      setState(() {
        _saveState = _SessionSaveState.failed;
      });
    }
  }

  void _restartSession() {
    if (_saveState != _SessionSaveState.saved) {
      return;
    }

    setState(() {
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

  // ==================================================
  // ACTIVE FLASHCARD VIEW (`Deck_3.png` / `Deck back OPtion 1_3.png`)
  // ==================================================

  Widget _buildActiveSession(Flashcard card) {
    final bool isAnswerVisible = session.isAnswerVisible;

    return ListView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      children: <Widget>[
        // Top bar: circular white close button, deck title, X of Y counter.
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

        // Rounded gold-on-translucent progress bar.
        ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
          child: LinearProgressIndicator(
            value: session.progress,
            minHeight: 8,
            backgroundColor: Colors.white.withValues(alpha: 0.2),
            valueColor: const AlwaysStoppedAnimation<Color>(
              AppColors.goldAccent,
            ),
          ),
        ),

        const SizedBox(height: 18),

        // Centered Owli mascot cleanly above the card.
        const Center(child: OwliMascotBadge(size: 76)),

        const SizedBox(height: 18),

        // Interactive Flashcard (straight 0°, 28.0 radius).
        _buildFlashcardSurface(card: card, isAnswerVisible: isAnswerVisible),

        const SizedBox(height: 24),

        // Front: single white "Reveal Answer" pill.
        // Back: "How did you do?" + Still Learning (warm cream) & Got It (white + mint check).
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

  Widget _buildFlashcardSurface({
    required Flashcard card,
    required bool isAnswerVisible,
  }) {
    final BorderRadius radius = BorderRadius.circular(AppSpacing.radiusCard);

    return DecoratedBox(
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
            ? Border.all(color: Colors.white, width: 2.2)
            : null,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.cosmicGradientBottom.withValues(alpha: 0.32),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('study_flashcard'),
          borderRadius: radius,
          onTap: _toggleAnswer,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 350),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 30),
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
        ),
      ),
    );
  }

  // ==================================================
  // SESSION COMPLETION (`Session_3.png`)
  // ==================================================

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
        // Celebratory confetti & star accents around OwliMascotBadge(size: 96).
        SizedBox(
          height: 158,
          child: Stack(
            alignment: Alignment.center,
            children: const <Widget>[
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(painter: _CelebrationConfettiPainter()),
                ),
              ),
              OwliMascotBadge(size: 96, showOrbits: true),
            ],
          ),
        ),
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

        // White CosmicCard with segmented mastery ring + 3 stat tiles.
        CosmicCard(
          showBackPlate: true,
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

        // White "Study Again" pill button.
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

        // Translucent "Back to Study Decks" pill button.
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

        // "View Deck Detail" text button.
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
          const Text(
            'Your answers are still available. '
            'Check your connection and try again.',
            textAlign: TextAlign.center,
            style: TextStyle(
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
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          CustomPaint(
            size: Size.square(size),
            painter: _SessionMasteryRingPainter(progress: percent / 100.0),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                '$percent%',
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

class _CelebrationConfettiPainter extends CustomPainter {
  const _CelebrationConfettiPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final List<({Offset pos, Size rect, Color color})> confetti =
        <({Offset pos, Size rect, Color color})>[
          (
            pos: Offset(size.width * 0.24, size.height * 0.14),
            rect: const Size(7, 15),
            color: AppColors.cosmicAqua,
          ),
          (
            pos: Offset(size.width * 0.08, size.height * 0.45),
            rect: const Size(8, 16),
            color: AppColors.goldAccent,
          ),
          (
            pos: Offset(size.width * 0.07, size.height * 0.72),
            rect: const Size(9, 9),
            color: AppColors.cosmicAqua,
          ),
          (
            pos: Offset(size.width * 0.14, size.height * 0.94),
            rect: const Size(7, 14),
            color: AppColors.orchidPink,
          ),
          (
            pos: Offset(size.width * 0.74, size.height * 0.09),
            rect: const Size(7, 15),
            color: AppColors.goldAccent,
          ),
          (
            pos: Offset(size.width * 0.67, size.height * 0.20),
            rect: const Size(10, 9),
            color: AppColors.orchidPink,
          ),
          (
            pos: Offset(size.width * 0.93, size.height * 0.34),
            rect: const Size(10, 9),
            color: AppColors.goldAccent,
          ),
          (
            pos: Offset(size.width * 0.92, size.height * 0.56),
            rect: const Size(8, 16),
            color: AppColors.orchidPink,
          ),
          (
            pos: Offset(size.width * 0.90, size.height * 0.92),
            rect: const Size(7, 14),
            color: AppColors.cosmicAqua,
          ),
        ];

    for (final item in confetti) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: item.pos,
            width: item.rect.width,
            height: item.rect.height,
          ),
          const Radius.circular(3.5),
        ),
        Paint()..color = item.color,
      );
    }

    final List<Offset> sparkles = <Offset>[
      Offset(size.width * 0.15, size.height * 0.24),
      Offset(size.width * 0.85, size.height * 0.19),
      Offset(size.width * 0.18, size.height * 0.78),
      Offset(size.width * 0.82, size.height * 0.76),
    ];

    final Paint sparklePaint = Paint()..color = Colors.white;
    for (final Offset center in sparkles) {
      const double arm = 6.5;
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
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
