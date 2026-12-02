import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/cosmic_motion.dart';
import '../../../../core/widgets/owli_mascot_badge.dart';

class SubjectDraft {
  const SubjectDraft({required this.name, required this.colorIndex});

  final String name;
  final int colorIndex;
}

/// Cosmic Purple New Subject modal matching `Add Subj_3.png`.
Future<SubjectDraft?> showNewSubjectDialog(BuildContext context) {
  return showDialog<SubjectDraft>(
    context: context,
    barrierColor: const Color(0xFF140933).withValues(alpha: 0.72),
    builder: (_) => const NewSubjectDialog(),
  );
}

class NewSubjectDialog extends StatefulWidget {
  const NewSubjectDialog({super.key});

  @override
  State<NewSubjectDialog> createState() => _NewSubjectDialogState();
}

class _NewSubjectDialogState extends State<NewSubjectDialog> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  int _selectedColorIndex = 0;

  static const double _badgeSize = 78;
  static const double _badgeOverlap = _badgeSize / 2;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    // TODO(data): create subject in Firestore under users/{uid}/subjects.
    Navigator.of(context).pop(
      SubjectDraft(
        name: _nameController.text.trim(),
        colorIndex: _selectedColorIndex,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: SingleChildScrollView(
        child: Stack(
          alignment: Alignment.topCenter,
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
                          'New Subject',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.deepPlum,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Give your notes a home.',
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
                                onTap: () =>
                                    setState(() => _selectedColorIndex = index),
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
                                onPressed: () => Navigator.of(context).pop(),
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
                                onPressed: _save,
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primaryPurple,
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size(0, 50),
                                  shape: const StadiumBorder(),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                ),
                                child: const FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    'Create Subject',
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
            const OwliMascotBadge.modal(),
          ],
        ),
      ),
    );
  }
}
