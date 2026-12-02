import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/cosmic_widgets.dart';
import '../../domain/models/note_item.dart';
import '../widgets/new_subject_dialog.dart';

enum NoteEditorAction { saved, deleted }

class NoteEditorResult {
  const NoteEditorResult._({
    required this.action,
    this.subjectId,
    this.title,
    this.body,
    this.createdSubjects = const <SubjectItem>[],
  });

  const NoteEditorResult.saved({
    required String subjectId,
    required String title,
    required String body,
    List<SubjectItem> createdSubjects = const <SubjectItem>[],
  }) : this._(
         action: NoteEditorAction.saved,
         subjectId: subjectId,
         title: title,
         body: body,
         createdSubjects: createdSubjects,
       );

  const NoteEditorResult.deleted() : this._(action: NoteEditorAction.deleted);

  final NoteEditorAction action;
  final String? subjectId;
  final String? title;
  final String? body;
  final List<SubjectItem> createdSubjects;
}

/// Cosmic Purple Create / Edit Note screen matching `New Note_3.png` and
/// `Edit Note_3.png`. Plain-text multiline note body without formatting toolbar.
class NoteEditorScreen extends StatefulWidget {
  const NoteEditorScreen({
    super.key,
    required this.subjects,
    this.initialNote,
    this.initialSubjectId,
    this.onCreateSubject,
  });

  final List<SubjectItem> subjects;
  final NoteItem? initialNote;
  final String? initialSubjectId;

  /// Optional host callback for creating a new subject inline via `+ Subject`.
  /// When provided, the host persists the subject and returns the created item.
  final Future<SubjectItem?> Function()? onCreateSubject;

  bool get isEditing => initialNote != null;

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController = TextEditingController(
    text: widget.initialNote?.title ?? '',
  );
  late final TextEditingController _bodyController = TextEditingController(
    text: widget.initialNote?.body ?? '',
  );

  late final List<SubjectItem> _subjects = List<SubjectItem>.of(widget.subjects);
  final List<SubjectItem> _inlineCreatedSubjects = <SubjectItem>[];
  late String? _selectedSubjectId = _resolveInitialSubjectId();

  String? _resolveInitialSubjectId() {
    final String? candidate =
        widget.initialNote?.subjectId ?? widget.initialSubjectId;
    if (candidate != null &&
        _subjects.any((SubjectItem s) => s.id == candidate)) {
      return candidate;
    }
    return null;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _addSubjectInline() async {
    SubjectItem? created;
    if (widget.onCreateSubject != null) {
      created = await widget.onCreateSubject!();
    } else {
      final SubjectDraft? draft = await showNewSubjectDialog(context);
      if (!mounted || draft == null) return;
      created = SubjectItem(
        id: 'subject-inline-${DateTime.now().microsecondsSinceEpoch}',
        name: draft.name,
        colorIndex: draft.colorIndex,
      );
      _inlineCreatedSubjects.add(created);
    }

    if (!mounted || created == null) return;
    setState(() {
      if (!_subjects.any((SubjectItem item) => item.id == created!.id)) {
        _subjects.add(created!);
      }
      _selectedSubjectId = created!.id;
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedSubjectId == null) return;

    if (widget.isEditing) {
      // TODO(data): update note in Firestore under users/{uid}/notes/{noteId}.
    } else {
      // TODO(data): create note in Firestore under users/{uid}/notes.
    }

    Navigator.of(context).pop(
      NoteEditorResult.saved(
        subjectId: _selectedSubjectId!,
        title: _titleController.text.trim(),
        body: _bodyController.text.trim(),
        createdSubjects: List<SubjectItem>.unmodifiable(_inlineCreatedSubjects),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0xFF140933).withValues(alpha: 0.72),
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.cardSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Text(
            'Delete note?',
            style: TextStyle(
              color: AppColors.deepPlum,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: const Text(
            'This note will be permanently removed.',
            style: TextStyle(color: AppColors.mutedPlum),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.destructiveRed,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
              ),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) return;
    // TODO(data): delete note in Firestore under users/{uid}/notes/{noteId}.
    Navigator.of(context).pop(const NoteEditorResult.deleted());
  }

  InputDecoration _fieldDecoration({required String hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: AppColors.mutedPlum.withValues(alpha: 0.75),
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
    return CosmicBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              // Top Cosmic Navigation Bar.
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Row(
                  children: <Widget>[
                    _CircleActionButton(
                      key: const ValueKey('note_editor_back_button'),
                      tooltip: 'Back',
                      onPressed: () => Navigator.of(context).maybePop(),
                      icon: const Icon(
                        Icons.chevron_left_rounded,
                        color: AppColors.deepPlum,
                        size: 26,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        widget.isEditing ? 'Edit Note' : 'New Note',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    if (widget.isEditing)
                      _CircleActionButton(
                        tooltip: 'Delete note',
                        onPressed: _confirmDelete,
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          color: AppColors.destructiveRed,
                          size: 22,
                        ),
                      )
                    else
                      const SizedBox(width: 44),
                  ],
                ),
              ),

              // Decorative tilted pill right-aligned below header.
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 6, 22, 8),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FloatingTagPill(
                    label: 'Catch a thought',
                    dotColor: AppColors.goldAccent,
                    tiltDegrees: -2.0,
                  ),
                ),
              ),

              // Scrollable White CosmicCard Form (0° straight).
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
                  child: CosmicCard(
                    showBackPlate: true,
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          const Text(
                            'Title',
                            style: TextStyle(
                              color: AppColors.deepPlum,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _titleController,
                            textCapitalization: TextCapitalization.sentences,
                            textInputAction: TextInputAction.next,
                            style: const TextStyle(
                              color: AppColors.deepPlum,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: _fieldDecoration(
                              hint: 'Enter note title',
                            ),
                            validator: (String? value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Enter a note title';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 18),

                          const Text(
                            'Subject',
                            style: TextStyle(
                              color: AppColors.deepPlum,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  key: ValueKey<String?>(_selectedSubjectId),
                                  initialValue: _selectedSubjectId,
                                  isExpanded: true,
                                  icon: const Icon(
                                    Icons.keyboard_arrow_down_rounded,
                                    color: AppColors.primaryPurple,
                                  ),
                                  dropdownColor: AppColors.cardSurface,
                                  style: const TextStyle(
                                    color: AppColors.deepPlum,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  decoration: _fieldDecoration(
                                    hint: 'Select subject',
                                  ),
                                  items: _subjects
                                      .map(
                                        (SubjectItem subject) =>
                                            DropdownMenuItem<String>(
                                              value: subject.id,
                                              child: Text(
                                                subject.name,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                      )
                                      .toList(),
                                  onChanged: (String? value) {
                                    setState(() => _selectedSubjectId = value);
                                  },
                                  validator: (String? value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Select a subject';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              SizedBox(
                                height: 54,
                                child: FilledButton(
                                  key: const ValueKey(
                                    'editor_add_subject_button',
                                  ),
                                  onPressed: _addSubjectInline,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.warmCream,
                                    foregroundColor:
                                        AppColors.warmCreamForeground,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                  ),
                                  child: const Text(
                                    '+ Subject',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),

                          const Text(
                            'Note',
                            style: TextStyle(
                              color: AppColors.deepPlum,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextFormField(
                            controller: _bodyController,
                            minLines: 8,
                            maxLines: null,
                            keyboardType: TextInputType.multiline,
                            textAlignVertical: TextAlignVertical.top,
                            style: const TextStyle(
                              color: AppColors.deepPlum,
                              fontSize: 15,
                              fontWeight: FontWeight.w500,
                              height: 1.5,
                            ),
                            decoration: _fieldDecoration(
                              hint: 'Start writing your note...',
                            ).copyWith(alignLabelWithHint: true),
                            validator: (String? value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Enter note content';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Bottom Cancel + Save Note / Save Changes bar.
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 18),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        key: const ValueKey('note_editor_cancel_button'),
                        onPressed: () => Navigator.of(context).pop(),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.16),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 54),
                          shape: const StadiumBorder(),
                        ),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 3,
                      child: FilledButton(
                        key: const ValueKey('note_editor_save_button'),
                        onPressed: _save,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.cardSurface,
                          foregroundColor: AppColors.deepPlum,
                          minimumSize: const Size(0, 54),
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          widget.isEditing ? 'Save Changes' : 'Save Note',
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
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

class _CircleActionButton extends StatelessWidget {
  const _CircleActionButton({
    super.key,
    required this.onPressed,
    required this.tooltip,
    required this.icon,
  });

  final VoidCallback onPressed;
  final String tooltip;
  final Widget icon;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: AppColors.cardSurface,
        fixedSize: const Size(44, 44),
        padding: EdgeInsets.zero,
        shadowColor: AppColors.cosmicGradientBottom.withValues(alpha: 0.28),
        elevation: 4,
      ),
      icon: icon,
    );
  }
}
