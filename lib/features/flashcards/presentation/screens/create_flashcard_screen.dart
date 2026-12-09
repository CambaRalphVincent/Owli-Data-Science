import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/cosmic_widgets.dart';
import '../../domain/models/flashcard.dart';

class FlashcardDraft {
  final String front;
  final String back;

  const FlashcardDraft({required this.front, required this.back});
}

/// Cosmic Purple Add / Edit Flashcard modal screen.
class CreateFlashcardScreen extends StatefulWidget {
  final String deckTitle;
  final Flashcard? initialCard;
  final Future<void> Function(FlashcardDraft draft)? onSubmit;

  const CreateFlashcardScreen({
    super.key,
    required this.deckTitle,
    this.initialCard,
    this.onSubmit,
  });

  @override
  State<CreateFlashcardScreen> createState() => _CreateFlashcardScreenState();
}

enum _FlashcardFocusedField { none, front, back }

class _CreateFlashcardScreenState extends State<CreateFlashcardScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _frontController;
  late final TextEditingController _backController;
  late final FocusNode _frontFocusNode;
  late final FocusNode _backFocusNode;
  late final AnimationController _hopController;
  late final Animation<double> _hopOffsetY;
  late final Animation<double> _hopScale;

  _FlashcardFocusedField _focusedField = _FlashcardFocusedField.none;
  bool _isSaving = false;
  bool _saveFailed = false;
  int _savedCount = 0;
  FlashcardDraft? _lastSavedDraft;

  static const double _badgeSize = 78;
  static const double _badgeOverlap = _badgeSize / 2;
  static const double _auraSize = 96;
  static const Color _frontFocusAuraColor = Color(0xFF7C2AE8);
  static const Color _backFocusAuraColor = Color(0xFFF59E0B);

  bool get _isEditing => widget.initialCard != null;

  @override
  void initState() {
    super.initState();

    _frontController = TextEditingController(
      text: widget.initialCard?.front ?? '',
    );

    _backController = TextEditingController(
      text: widget.initialCard?.back ?? '',
    );

    _frontFocusNode = FocusNode()..addListener(_handleFocusChange);
    _backFocusNode = FocusNode()..addListener(_handleFocusChange);

    _hopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _hopOffsetY = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: 0.0,
          end: -12.0,
        ).chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 45,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(
          begin: -12.0,
          end: 0.0,
        ).chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 55,
      ),
    ]).animate(_hopController);
    _hopScale = TweenSequence<double>(<TweenSequenceItem<double>>[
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
    ]).animate(_hopController);
  }

  void _handleFocusChange() {
    final _FlashcardFocusedField next = _frontFocusNode.hasFocus
        ? _FlashcardFocusedField.front
        : (_backFocusNode.hasFocus
              ? _FlashcardFocusedField.back
              : _FlashcardFocusedField.none);
    if (next != _focusedField && mounted) {
      setState(() {
        _focusedField = next;
      });
    }
  }

  @override
  void dispose() {
    _frontFocusNode
      ..removeListener(_handleFocusChange)
      ..dispose();
    _backFocusNode
      ..removeListener(_handleFocusChange)
      ..dispose();
    _hopController.dispose();
    _frontController.dispose();
    _backController.dispose();
    super.dispose();
  }

  bool get _hasUnsavedChanges =>
      _frontController.text.trim() !=
          (widget.initialCard?.front ?? '').trim() ||
      _backController.text.trim() !=
          (widget.initialCard?.back ?? '').trim();

  Future<void> _closeScreen() async {
    if (_isSaving) return;
    if (!_hasUnsavedChanges) {
      Navigator.of(context).pop(_lastSavedDraft);
      return;
    }
    final CosmicUnsavedChangesChoice? choice =
        await showCosmicUnsavedChangesDialog(context);
    if (!mounted || choice == null || choice == CosmicUnsavedChangesChoice.cancel) {
      return;
    }
    if (choice == CosmicUnsavedChangesChoice.discard) {
      Navigator.of(context).pop(_lastSavedDraft);
    } else {
      await _submitFlashcard(confirmEdit: false);
    }
  }

  Future<void> _submitFlashcard({
    bool addAnother = false,
    bool confirmEdit = true,
  }) async {
    if (_isSaving || !_formKey.currentState!.validate()) {
      return;
    }

    if (_isEditing && confirmEdit && _hasUnsavedChanges) {
      final bool? confirmed = await showCosmicConfirmDialog(
        context,
        title: 'Save changes?',
        message: 'Apply your updates to this flashcard?',
        confirmLabel: 'Save Changes',
        isDestructive: false,
      );
      if (!mounted || confirmed != true) return;
    }

    final FlashcardDraft draft = FlashcardDraft(
      front: _frontController.text.trim(),
      back: _backController.text.trim(),
    );

    final Future<void> Function(FlashcardDraft draft)? callback =
        widget.onSubmit;

    // Preserve the existing draft-returning behavior.
    if (callback == null) {
      Navigator.of(context).pop(draft);
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isSaving = true;
      _saveFailed = false;
    });

    try {
      await callback(draft);

      if (!mounted) return;

      if (addAnother && !_isEditing) {
        setState(() {
          _isSaving = false;
          _savedCount++;
          _lastSavedDraft = draft;
          _frontController.clear();
          _backController.clear();
        });
        _hopController.forward(from: 0.0);
        return;
      }

      Navigator.of(context).pop(draft);
    } catch (error) {
      debugPrint('Flashcard save failed: ${error.runtimeType}');

      if (!mounted) return;

      setState(() {
        _isSaving = false;
        _saveFailed = true;
      });
    }
  }

  InputDecoration _fieldDecoration({
    required String hint,
    required Color fillColor,
    required Color borderColor,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: AppColors.mutedPlum.withValues(alpha: 0.72),
        fontSize: 14.5,
        fontWeight: FontWeight.w500,
      ),
      alignLabelWithHint: true,
      filled: true,
      fillColor: fillColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
        borderSide: const BorderSide(
          color: AppColors.primaryPurple,
          width: 1.6,
        ),
      ),
    );
  }

  Widget _buildReactiveMascotStage() {
    final Color? auraColor = switch (_focusedField) {
      _FlashcardFocusedField.front => _frontFocusAuraColor,
      _FlashcardFocusedField.back => _backFocusAuraColor,
      _FlashcardFocusedField.none => null,
    };
    final double tiltTurns = switch (_focusedField) {
      _FlashcardFocusedField.front => -4.0 / 360.0,
      _FlashcardFocusedField.back => 4.0 / 360.0,
      _FlashcardFocusedField.none => 0.0,
    };

    return SizedBox(
      width: _auraSize,
      height: _auraSize,
      child: AnimatedBuilder(
        animation: _hopController,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: <Widget>[
            AnimatedContainer(
              key: const ValueKey('flashcard_owli_aura'),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: _auraSize,
              height: _auraSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: auraColor?.withValues(alpha: 0.24) ?? Colors.transparent,
                boxShadow: auraColor == null
                    ? const <BoxShadow>[]
                    : <BoxShadow>[
                        BoxShadow(
                          color: auraColor.withValues(alpha: 0.48),
                          blurRadius: 24,
                          spreadRadius: 4,
                        ),
                      ],
              ),
            ),
            AnimatedRotation(
              key: const ValueKey('flashcard_owli_focus_tilt'),
              turns: tiltTurns,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: const OwliMascotBadge.modal(),
            ),
          ],
        ),
        builder: (BuildContext context, Widget? child) {
          return Transform.translate(
            key: const ValueKey('flashcard_owli_hop_transform'),
            offset: Offset(0, _hopOffsetY.value),
            child: Transform.scale(scale: _hopScale.value, child: child),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<FlashcardDraft>(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, FlashcardDraft? result) {
        if (!didPop) unawaited(_closeScreen());
      },
      child: CosmicBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                clipBehavior: Clip.none,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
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
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusCard,
                          ),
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
                          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                          child: Form(
                            key: _formKey,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                SizedBox(
                                  height: 38,
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: IconButton(
                                      key: const ValueKey(
                                        'close_flashcard_modal_button',
                                      ),
                                      tooltip: 'Close',
                                      onPressed: _isSaving
                                          ? null
                                          : _closeScreen,
                                      style: IconButton.styleFrom(
                                        backgroundColor: AppColors.softLavender,
                                        foregroundColor: AppColors.deepPlum,
                                        fixedSize: const Size(38, 38),
                                        padding: EdgeInsets.zero,
                                      ),
                                      icon: const Icon(
                                        Icons.close_rounded,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _isEditing
                                      ? 'Edit Flashcard'
                                      : 'Add Flashcard',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppColors.deepPlum,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.3,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Deck: ${widget.deckTitle}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppColors.mutedPlum,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 20),

                                Row(
                                  children: <Widget>[
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.primaryPurple,
                                        borderRadius: BorderRadius.circular(
                                          AppSpacing.radiusPill,
                                        ),
                                      ),
                                      child: const Text(
                                        'FRONT',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.6,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    const Text(
                                      'Question',
                                      style: TextStyle(
                                        color: AppColors.deepPlum,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                TextFormField(
                                  maxLength: 10000,
                                  buildCounter:
                                      (
                                        BuildContext context, {
                                        required int currentLength,
                                        required bool isFocused,
                                        required int? maxLength,
                                      }) => null,
                                  controller: _frontController,
                                  focusNode: _frontFocusNode,
                                  enabled: !_isSaving,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                  minLines: 3,
                                  maxLines: 6,
                                  style: const TextStyle(
                                    color: AppColors.deepPlum,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  decoration: _fieldDecoration(
                                    hint: 'Type your question...',
                                    fillColor: AppColors.softLavender,
                                    borderColor: AppColors.lavenderBorder,
                                  ),
                                  validator: (String? value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return 'Please enter a question.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 18),

                                Row(
                                  children: <Widget>[
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppColors.warmCream,
                                        borderRadius: BorderRadius.circular(
                                          AppSpacing.radiusPill,
                                        ),
                                      ),
                                      child: const Text(
                                        'BACK',
                                        style: TextStyle(
                                          color: AppColors.warmCreamForeground,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.6,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    const Text(
                                      'Answer',
                                      style: TextStyle(
                                        color: AppColors.deepPlum,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                TextFormField(
                                  maxLength: 10000,
                                  buildCounter:
                                      (
                                        BuildContext context, {
                                        required int currentLength,
                                        required bool isFocused,
                                        required int? maxLength,
                                      }) => null,
                                  controller: _backController,
                                  focusNode: _backFocusNode,
                                  enabled: !_isSaving,
                                  textCapitalization:
                                      TextCapitalization.sentences,
                                  minLines: 3,
                                  maxLines: 7,
                                  style: const TextStyle(
                                    color: AppColors.deepPlum,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  decoration: _fieldDecoration(
                                    hint: 'Type the answer...',
                                    fillColor: AppColors.warmCream.withValues(
                                      alpha: 0.45,
                                    ),
                                    borderColor: const Color(0xFFF3DDA2),
                                  ),
                                  validator: (String? value) {
                                    if (value == null || value.trim().isEmpty) {
                                      return 'Please enter an answer.';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 18),

                                if (_savedCount > 0 && !_saveFailed) ...<Widget>[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.positiveMint.withValues(
                                        alpha: 0.12,
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Text(
                                      '$_savedCount '
                                      '${_savedCount == 1 ? 'card' : 'cards'} '
                                      'added to ${widget.deckTitle}',
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: AppColors.positiveMint,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                ],

                                if (_saveFailed) ...<Widget>[
                                  Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: AppColors.destructiveRed
                                          .withValues(alpha: 0.08),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(
                                        color: AppColors.destructiveRed
                                            .withValues(alpha: 0.28),
                                      ),
                                    ),
                                    child: const Text(
                                      'Unable to confirm the save. '
                                      'Your input has been preserved. '
                                      'Check your deck before retrying if '
                                      'the connection was interrupted.',
                                      key: ValueKey('flashcard_save_error'),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: AppColors.destructiveRed,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                ],

                                FilledButton(
                                  key: const ValueKey(
                                    'submit_flashcard_button',
                                  ),
                                  onPressed: _isSaving
                                      ? null
                                      : () => _submitFlashcard(),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.primaryPurple,
                                    foregroundColor: Colors.white,
                                    disabledBackgroundColor:
                                        AppColors.primaryPurple.withValues(
                                          alpha: 0.55,
                                        ),
                                    disabledForegroundColor: Colors.white,
                                    minimumSize: const Size.fromHeight(52),
                                    shape: const StadiumBorder(),
                                  ),
                                  child: _isSaving
                                      ? const Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: <Widget>[
                                            SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: Colors.white,
                                              ),
                                            ),
                                            SizedBox(width: 12),
                                            Text(
                                              'Saving...',
                                              key: ValueKey(
                                                'flashcard_saving_state',
                                              ),
                                              style: TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        )
                                      : Text(
                                          _isEditing
                                              ? 'Save Changes'
                                              : 'Save Card',
                                          style: const TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                ),

                                if (!_isEditing) ...<Widget>[
                                  const SizedBox(height: 10),
                                  FilledButton(
                                    key: const ValueKey(
                                      'save_and_add_another_button',
                                    ),
                                    onPressed: _isSaving
                                        ? null
                                        : () => _submitFlashcard(
                                            addAnother: true,
                                          ),
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.softLavender,
                                      foregroundColor: AppColors.deepPlum,
                                      minimumSize: const Size.fromHeight(50),
                                      shape: const StadiumBorder(),
                                    ),
                                    child: const Text(
                                      'Save & Add Another',
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                      ),
                    ),
                    Positioned(
                      top: -(_auraSize - _badgeSize) / 2,
                      child: _buildReactiveMascotStage(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
