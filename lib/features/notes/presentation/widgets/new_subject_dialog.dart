import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/cosmic_dialogs.dart';
import '../../../../core/widgets/cosmic_motion.dart';
import '../../../../core/widgets/owli_mascot_badge.dart';

class SubjectDraft {
  const SubjectDraft({required this.name, required this.colorIndex});

  final String name;
  final int colorIndex;
}

/// Presents [NewSubjectDialog] over a dimmed cosmic scrim.
Future<SubjectDraft?> showNewSubjectDialog(
  BuildContext context, {
  String? initialName,
  int initialColorIndex = 0,
}) {
  return showDialog<SubjectDraft>(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0xFF140933).withValues(alpha: 0.72),
    builder: (_) => NewSubjectDialog(
      initialName: initialName,
      initialColorIndex: initialColorIndex,
    ),
  );
}

class NewSubjectDialog extends StatefulWidget {
  const NewSubjectDialog({
    super.key,
    this.initialName,
    this.initialColorIndex = 0,
  });

  final String? initialName;
  final int initialColorIndex;

  bool get isEditing => initialName != null;

  @override
  State<NewSubjectDialog> createState() => _NewSubjectDialogState();
}

class _NewSubjectDialogState extends State<NewSubjectDialog>
    with TickerProviderStateMixin {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late int _selectedColorIndex;
  late bool _hasSubjectName;
  double _swatchTiltDirection = 1.0;

  late final AnimationController _entranceController;
  late final Animation<double> _entranceScale;
  late final Animation<double> _entranceTiltRad;

  late final AnimationController _swatchBounceController;
  late final Animation<double> _swatchBounceScale;
  late final Animation<double> _swatchBounceTiltRad;

  static const double _badgeSize = 78;
  static const double _badgeOverlap = _badgeSize / 2;
  static const double _auraSize = 94;
  static const double _degToRad = math.pi / 180.0;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName ?? '');
    _selectedColorIndex = widget.initialColorIndex.clamp(
      0,
      AppColors.subjectTags.length - 1,
    );
    _hasSubjectName = _nameController.text.trim().isNotEmpty;
    _nameController.addListener(_handleNameChanged);

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _entranceScale = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 0.68, end: 1.08)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 56,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1.08, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 44,
      ),
    ]).animate(_entranceController);

    _entranceTiltRad = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 0.0, end: -6.0 * _degToRad)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 28,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: -6.0 * _degToRad, end: 6.0 * _degToRad)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 38,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 6.0 * _degToRad, end: 0.0)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 34,
      ),
    ]).animate(_entranceController);

    _swatchBounceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _swatchBounceScale = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1.0, end: 1.09)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 50,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1.09, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 50,
      ),
    ]).animate(_swatchBounceController);

    _swatchBounceTiltRad = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 0.0, end: 4.5 * _degToRad)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 50,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 4.5 * _degToRad, end: 0.0)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 50,
      ),
    ]).animate(_swatchBounceController);

    _entranceController.forward();
  }

  void _handleNameChanged() {
    final bool hasName = _nameController.text.trim().isNotEmpty;
    if (hasName != _hasSubjectName) {
      setState(() => _hasSubjectName = hasName);
    }
  }

  void _onColorSelected(int index) {
    if (index == _selectedColorIndex) return;
    setState(() {
      _selectedColorIndex = index;
      _swatchTiltDirection = index.isEven ? -1.0 : 1.0;
    });
    _swatchBounceController.forward(from: 0.0);
  }

  @override
  void dispose() {
    _nameController.removeListener(_handleNameChanged);
    _nameController.dispose();
    _swatchBounceController.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  bool get _hasUnsavedChanges =>
      _nameController.text.trim() != (widget.initialName ?? '').trim() ||
      _selectedColorIndex != widget.initialColorIndex;

  Future<void> _requestClose() async {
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
      await _save(confirmEdit: false);
    }
  }

  Future<void> _save({bool confirmEdit = true}) async {
    if (!_formKey.currentState!.validate()) return;
    if (widget.isEditing && confirmEdit && _hasUnsavedChanges) {
      final bool? confirmed = await showCosmicConfirmDialog(
        context,
        title: 'Save changes?',
        message: 'Apply your updates to this subject?',
        confirmLabel: 'Save Changes',
        isDestructive: false,
      );
      if (!mounted || confirmed != true) return;
    }
    // The host screen persists this draft through NotesRepository.
    Navigator.of(context).pop(
      SubjectDraft(
        name: _nameController.text.trim(),
        colorIndex: _selectedColorIndex,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Color selectedColor = AppColors.subjectTags[_selectedColorIndex];
    final Listenable mascotMotion = Listenable.merge(<Listenable>[
      _entranceController,
      _swatchBounceController,
    ]);

    return PopScope<SubjectDraft>(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, SubjectDraft? result) {
        if (!didPop) unawaited(_requestClose());
      },
      child: Dialog(
        backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: SingleChildScrollView(
        clipBehavior: Clip.none,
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
                  padding: const EdgeInsets.fromLTRB(22, 14, 22, 24),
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
                              key: const ValueKey('new_subject_close_button'),
                              tooltip: 'Close',
                              onPressed: _requestClose,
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
                        Text(
                          widget.isEditing ? 'Edit Subject' : 'New Subject',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.deepPlum,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.isEditing
                              ? 'Update the name or color tag.'
                              : 'Give your notes a home.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.mutedPlum,
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 22),
                        const Text(
                          'Subject name',
                          style: TextStyle(
                            color: AppColors.deepPlum,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: _nameController,
                          autofocus: true,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _save(),
                          style: const TextStyle(
                            color: AppColors.deepPlum,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
                            hintText: 'e.g. Biology 101',
                            hintStyle: TextStyle(
                              color: AppColors.mutedPlum.withValues(alpha: 0.72),
                              fontWeight: FontWeight.w500,
                            ),
                            filled: true,
                            fillColor: AppColors.softLavender,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 16,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusInput,
                              ),
                              borderSide: const BorderSide(
                                color: AppColors.lavenderBorder,
                              ),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusInput,
                              ),
                              borderSide: const BorderSide(
                                color: AppColors.lavenderBorder,
                              ),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusInput,
                              ),
                              borderSide: const BorderSide(
                                color: AppColors.primaryPurple,
                                width: 1.6,
                              ),
                            ),
                          ),
                          validator: (String? value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Enter a subject name';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'Pick a color',
                          style: TextStyle(
                            color: AppColors.deepPlum,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: List<Widget>.generate(
                            AppColors.subjectTags.length,
                            (int index) {
                              final Color swatch = AppColors.subjectTags[index];
                              final bool isSelected =
                                  index == _selectedColorIndex;
                              return InkResponse(
                                onTap: () => _onColorSelected(index),
                                radius: 24,
                                child: Semantics(
                                  label: 'Color tag ${index + 1}',
                                  selected: isSelected,
                                  button: true,
                                  child: Container(
                                    width: 42,
                                    height: 42,
                                    padding: const EdgeInsets.all(3),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: isSelected
                                            ? AppColors.deepPlum
                                            : Colors.transparent,
                                        width: 2.2,
                                      ),
                                    ),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: swatch,
                                        shape: BoxShape.circle,
                                      ),
                                      child: isSelected
                                          ? const Icon(
                                              Icons.check_rounded,
                                              size: 18,
                                              color: Colors.white,
                                            )
                                          : null,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: <Widget>[
                            Expanded(
                              flex: 2,
                              child: FilledButton(
                                onPressed: _requestClose,
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.softLavender,
                                  foregroundColor: AppColors.deepPlum,
                                  minimumSize: const Size(0, 50),
                                  shape: const StadiumBorder(),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                                child: const Text(
                                  'Cancel',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 3,
                              child: FilledButton(
                                key: const ValueKey(
                                  'create_subject_submit_button',
                                ),
                                onPressed: () => _save(),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primaryPurple,
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size(0, 50),
                                  shape: const StadiumBorder(),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    widget.isEditing ? 'Save Changes' : 'Create Subject',
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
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
            ),
            SizedBox(
              width: _badgeSize,
              height: _badgeSize,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: <Widget>[
                  Positioned(
                    width: _auraSize,
                    height: _auraSize,
                    child: IgnorePointer(
                      child: AnimatedContainer(
                        key: const ValueKey('new_subject_owli_aura'),
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        width: _auraSize,
                        height: _auraSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: <Color>[
                              selectedColor.withValues(alpha: 0.42),
                              selectedColor.withValues(alpha: 0.16),
                              selectedColor.withValues(alpha: 0.0),
                            ],
                            stops: const <double>[0.45, 0.78, 1.0],
                          ),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: selectedColor.withValues(alpha: 0.34),
                              blurRadius: 22,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  AnimatedBuilder(
                    animation: mascotMotion,
                    builder: (BuildContext context, Widget? child) {
                      final double scale =
                          _entranceScale.value * _swatchBounceScale.value;
                      final double tiltRad =
                          _entranceTiltRad.value +
                          (_swatchBounceTiltRad.value * _swatchTiltDirection);
                      return Transform.scale(
                        key: const ValueKey('new_subject_owli_scale'),
                        scale: scale,
                        child: Transform.rotate(
                          key: const ValueKey('new_subject_owli_tilt'),
                          angle: tiltRad,
                          child: child,
                        ),
                      );
                    },
                    child: AnimatedRotation(
                      key: const ValueKey('new_subject_owli_typing_tilt'),
                      turns: _hasSubjectName ? 3.5 / 360.0 : 0.0,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      child: const OwliMascotBadge.modal(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
