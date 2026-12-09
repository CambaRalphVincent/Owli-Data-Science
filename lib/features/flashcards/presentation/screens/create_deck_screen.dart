import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/cosmic_widgets.dart';
import '../../domain/models/deck.dart';

class DeckDraft {
  final String title;
  final String description;

  const DeckDraft({required this.title, required this.description});
}

class CreateDeckScreen extends StatefulWidget {
  final Deck? initialDeck;
  final Future<void> Function(DeckDraft draft)? onSubmit;

  const CreateDeckScreen({super.key, this.initialDeck, this.onSubmit});

  @override
  State<CreateDeckScreen> createState() => _CreateDeckScreenState();
}

class _CreateDeckScreenState extends State<CreateDeckScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;

  bool _isSaving = false;
  bool _saveFailed = false;

  bool get _isEditing => widget.initialDeck != null;

  @override
  void initState() {
    super.initState();

    _titleController = TextEditingController(
      text: widget.initialDeck?.title ?? '',
    );

    _descriptionController = TextEditingController(
      text: widget.initialDeck?.description ?? '',
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  bool get _hasUnsavedChanges =>
      _titleController.text.trim() !=
          (widget.initialDeck?.title ?? '').trim() ||
      _descriptionController.text.trim() !=
          (widget.initialDeck?.description ?? '').trim();

  Future<void> _requestClose() async {
    if (_isSaving) return;
    if (!_hasUnsavedChanges) {
      Navigator.of(context).pop();
      return;
    }
    final CosmicUnsavedChangesChoice? choice =
        await showCosmicUnsavedChangesDialog(context);
    if (!mounted || choice == null || choice == CosmicUnsavedChangesChoice.cancel) {
      return;
    }
    if (choice == CosmicUnsavedChangesChoice.discard) {
      Navigator.of(context).pop();
    } else {
      await _submitDeck(confirmEdit: false);
    }
  }

  Future<void> _submitDeck({bool confirmEdit = true}) async {
    if (_isSaving || !_formKey.currentState!.validate()) {
      return;
    }

    if (_isEditing && confirmEdit && _hasUnsavedChanges) {
      final bool? confirmed = await showCosmicConfirmDialog(
        context,
        title: 'Save changes?',
        message: 'Apply your updates to this deck?',
        confirmLabel: 'Save Changes',
        isDestructive: false,
      );
      if (!mounted || confirmed != true) return;
    }

    final DeckDraft draft = DeckDraft(
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
    );

    final Future<void> Function(DeckDraft draft)? callback = widget.onSubmit;

    // Preserve the existing draft-returning behavior.
    if (callback == null) {
      Navigator.pop(context, draft);
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isSaving = true;
      _saveFailed = false;
    });

    try {
      await callback(draft);

      if (!mounted) {
        return;
      }

      // Close only after the repository confirms saving.
      Navigator.pop(context, draft);
    } catch (error) {
      debugPrint('Deck save failed: ${error.runtimeType}');

      if (!mounted) {
        return;
      }

      setState(() {
        _isSaving = false;
        _saveFailed = true;
      });
    }
  }

  InputDecoration _inputDecoration({required String hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: AppColors.mutedPlum.withValues(alpha: 0.72),
        fontSize: 15,
        fontWeight: FontWeight.w500,
      ),
      filled: true,
      fillColor: AppColors.softLavender,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
        borderSide: const BorderSide(color: AppColors.lavenderBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusInput),
        borderSide: const BorderSide(color: AppColors.lavenderBorder),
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

  @override
  Widget build(BuildContext context) {
    return PopScope<DeckDraft>(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, DeckDraft? result) {
        if (!didPop) unawaited(_requestClose());
      },
      child: CosmicBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                  child: Row(
                    children: <Widget>[
                      IconButton(
                        tooltip: 'Back',
                        onPressed: _isSaving ? null : _requestClose,
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.cardSurface,
                          foregroundColor: AppColors.deepPlum,
                          fixedSize: const Size(44, 44),
                          padding: EdgeInsets.zero,
                        ),
                        icon: const Icon(Icons.chevron_left_rounded, size: 26),
                      ),
                      Expanded(
                        child: Text(
                          _isEditing ? 'Edit Deck' : 'New Deck',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                      const SizedBox(width: 44),
                    ],
                  ),
                ),
                Expanded(
                  child: Form(
                    key: _formKey,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                      children: <Widget>[
                        const Center(
                          child: OwliMascotBadge(size: 74, showOrbits: true),
                        ),
                        const SizedBox(height: 14),
                        CosmicCard(
                          showBackPlate: true,
                          padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Text(
                                _isEditing
                                    ? 'Update your deck'
                                    : 'Start learning something new',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: AppColors.deepPlum,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Organize your flashcards into a deck.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: AppColors.mutedPlum,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 22),

                              const Text(
                                'Deck title',
                                style: TextStyle(
                                  color: AppColors.deepPlum,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: _titleController,
                                enabled: !_isSaving,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                textInputAction: TextInputAction.next,
                                maxLength: 80,
                                style: const TextStyle(
                                  color: AppColors.deepPlum,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                                decoration: _inputDecoration(
                                  hint: 'e.g. Automata Theory',
                                ),
                                validator: (String? value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Please enter a deck title.';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),

                              const Text(
                                'Description (optional)',
                                style: TextStyle(
                                  color: AppColors.deepPlum,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextFormField(
                                controller: _descriptionController,
                                enabled: !_isSaving,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                minLines: 3,
                                maxLines: 5,
                                maxLength: 200,
                                style: const TextStyle(
                                  color: AppColors.deepPlum,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                ),
                                decoration: _inputDecoration(
                                  hint: 'What is this deck about?',
                                ),
                              ),
                              const SizedBox(height: 16),

                              if (_saveFailed) ...<Widget>[
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: AppColors.destructiveRed.withValues(
                                      alpha: 0.08,
                                    ),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: AppColors.destructiveRed
                                          .withValues(alpha: 0.28),
                                    ),
                                  ),
                                  child: const Text(
                                    'Unable to confirm deck creation. '
                                    'Your input has been preserved. '
                                    'If the connection was interrupted, '
                                    'check your library before trying again.',
                                    key: ValueKey('deck_save_error'),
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
                                key: const ValueKey('submit_deck_button'),
                                onPressed: _isSaving ? null : _submitDeck,
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primaryPurple,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor:
                                      AppColors.primaryPurple.withValues(
                                        alpha: 0.55,
                                      ),
                                  disabledForegroundColor: Colors.white,
                                  minimumSize: const Size.fromHeight(54),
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
                                            key: ValueKey('deck_saving_state'),
                                            style: TextStyle(
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      )
                                    : Text(
                                        _isEditing
                                            ? 'Save Changes'
                                            : 'Create Deck',
                                        style: const TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                _isEditing
                                    ? 'Your existing flashcards will be preserved.'
                                    : 'You can add flashcards after creating your deck.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.mutedPlum,
                                  fontWeight: FontWeight.w500,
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
      ),
    );
  }
}
