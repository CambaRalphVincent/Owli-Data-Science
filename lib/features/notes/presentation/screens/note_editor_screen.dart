import 'dart:async';
import 'dart:math' as math;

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
    this.tags = const <String>[],
    this.createdSubjects = const <SubjectItem>[],
  });

  const NoteEditorResult.saved({
    required String subjectId,
    required String title,
    required String body,
    List<String> tags = const <String>[],
    List<SubjectItem> createdSubjects = const <SubjectItem>[],
  }) : this._(
         action: NoteEditorAction.saved,
         subjectId: subjectId,
         title: title,
         body: body,
         tags: tags,
         createdSubjects: createdSubjects,
       );

  const NoteEditorResult.deleted() : this._(action: NoteEditorAction.deleted);

  final NoteEditorAction action;
  final String? subjectId;
  final String? title;
  final String? body;
  final List<String> tags;
  final List<SubjectItem> createdSubjects;
}

/// Cosmic Purple Create / Edit Note screen with plain-text multiline body.
class NoteEditorScreen extends StatefulWidget {
  const NoteEditorScreen({
    super.key,
    required this.subjects,
    this.initialNote,
    this.initialTitle,
    this.initialBody,
    this.initialSubjectId,
    this.onCreateSubject,
  });

  final List<SubjectItem> subjects;
  final NoteItem? initialNote;
  final String? initialTitle;
  final String? initialBody;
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
  final GlobalKey<FormFieldState<String>> _subjectFieldKey =
      GlobalKey<FormFieldState<String>>();

  late final TextEditingController _titleController = TextEditingController(
    text: widget.initialNote?.title ?? widget.initialTitle ?? '',
  );
  late final TextEditingController _bodyController = TextEditingController(
    text: widget.initialNote?.body ?? widget.initialBody ?? '',
  );
  late final TextEditingController _tagsController = TextEditingController(
    text: widget.initialNote?.tags.join(', ') ?? '',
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
    _tagsController.dispose();
    super.dispose();
  }

  void _formatBody({
    required String prefix,
    String suffix = '',
    bool prefixEachLine = false,
  }) {
    final TextEditingValue value = _bodyController.value;
    final String text = value.text;
    final TextSelection selection = value.selection;
    final int selectionStart = selection.start < 0 ? text.length : selection.start;
    final int selectionEnd = selection.end < 0 ? selectionStart : selection.end;

    int start = selectionStart.clamp(0, text.length);
    int end = selectionEnd.clamp(start, text.length);
    if (prefixEachLine) {
      start = text.lastIndexOf('\n', start - 1) + 1;
      final int nextNewline = text.indexOf('\n', end);
      end = nextNewline < 0 ? text.length : nextNewline;
    }

    final String selected = text.substring(start, end);
    final String replacement = prefixEachLine
        ? selected
              .split('\n')
              .map((String line) => '$prefix$line')
              .join('\n')
        : '$prefix$selected$suffix';
    final String updated = text.replaceRange(start, end, replacement);
    final int selectionOffset = prefixEachLine
        ? (start + replacement.length).clamp(0, updated.length)
        : selected.isEmpty
        ? start + prefix.length
        : start + replacement.length;
    _bodyController.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: selectionOffset),
    );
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
    _subjectFieldKey.currentState?.didChange(created.id);
    if (_subjectFieldKey.currentState?.hasError ?? false) {
      _subjectFieldKey.currentState?.validate();
    }
  }

  bool get _hasUnsavedChanges {
    if (!widget.isEditing) {
      return _titleController.text.trim().isNotEmpty ||
          _bodyController.text.trim().isNotEmpty ||
          _tagsController.text.trim().isNotEmpty;
    }
    return _titleController.text.trim() != widget.initialNote!.title.trim() ||
        _bodyController.text.trim() != widget.initialNote!.body.trim() ||
        _tagsController.text.trim() != widget.initialNote!.tags.join(', ').trim() ||
        _selectedSubjectId != _resolveInitialSubjectId();
  }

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
    if (_selectedSubjectId == null) return;
    if (widget.isEditing && confirmEdit) {
      final bool? confirmed = await showCosmicConfirmDialog(
        context,
        title: 'Save changes?',
        message: 'Apply your updates to this note?',
        confirmLabel: 'Save Changes',
        isDestructive: false,
      );
      if (!mounted || confirmed != true) return;
    }

    // The host screen persists this result through NotesRepository.

    Navigator.of(context).pop(
      NoteEditorResult.saved(
        subjectId: _selectedSubjectId!,
        title: _titleController.text.trim(),
        body: _bodyController.text.trim(),
        tags: _tagsController.text
            .split(',')
            .map((String tag) => tag.trim().toLowerCase())
            .where((String tag) => tag.isNotEmpty)
            .toSet()
            .toList(growable: false),
        createdSubjects: List<SubjectItem>.unmodifiable(_inlineCreatedSubjects),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final bool? confirmed = await showCosmicConfirmDialog(
      context,
      title: 'Move note to Trash?',
      message: 'You can restore this note for 30 days.',
    );

    if (!mounted || confirmed != true) return;
    // The host screen deletes the note through NotesRepository.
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
    return PopScope<NoteEditorResult>(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, NoteEditorResult? result) {
        if (!didPop) unawaited(_requestClose());
      },
      child: CosmicBackground(
        child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                child: Row(
                  children: <Widget>[
                    _CircleActionButton(
                      key: const ValueKey('note_editor_back_button'),
                      tooltip: 'Back',
                      onPressed: _requestClose,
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
                        tooltip: 'Move note to Trash',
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
                                child: _CosmicSubjectPickerField(
                                  fieldKey: _subjectFieldKey,
                                  subjects: _subjects,
                                  selectedSubjectId: _selectedSubjectId,
                                  onChanged: (String value) {
                                    setState(() => _selectedSubjectId = value);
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
                          TextFormField(
                            controller: _tagsController,
                            textCapitalization: TextCapitalization.none,
                            style: const TextStyle(color: AppColors.deepPlum),
                            decoration: _fieldDecoration(
                              hint: 'biology, chapter 2, exam review',
                            ).copyWith(labelText: 'Tags · comma separated'),
                            validator: (String? value) {
                              final List<String> tags = (value ?? '')
                                  .split(',')
                                  .map((String tag) => tag.trim())
                                  .where((String tag) => tag.isNotEmpty)
                                  .toList(growable: false);
                              if (tags.length > 10 ||
                                  tags.any((String tag) => tag.length > 30)) {
                                return 'Use up to 10 tags, each up to 30 characters.';
                              }
                              return null;
                            },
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
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: <Widget>[
                                _FormatAction(
                                  tooltip: 'Bold selected text',
                                  icon: Icons.format_bold_rounded,
                                  onPressed: () => _formatBody(
                                    prefix: '**',
                                    suffix: '**',
                                  ),
                                ),
                                _FormatAction(
                                  tooltip: 'Italic selected text',
                                  icon: Icons.format_italic_rounded,
                                  onPressed: () => _formatBody(
                                    prefix: '*',
                                    suffix: '*',
                                  ),
                                ),
                                _FormatAction(
                                  tooltip: 'Highlight selected text',
                                  icon: Icons.highlight_rounded,
                                  onPressed: () => _formatBody(
                                    prefix: '==',
                                    suffix: '==',
                                  ),
                                ),
                                _FormatAction(
                                  tooltip: 'Code selected text',
                                  icon: Icons.code_rounded,
                                  onPressed: () => _formatBody(
                                    prefix: '`',
                                    suffix: '`',
                                  ),
                                ),
                                _FormatAction(
                                  tooltip: 'Heading',
                                  icon: Icons.title_rounded,
                                  onPressed: () => _formatBody(
                                    prefix: '## ',
                                    prefixEachLine: true,
                                  ),
                                ),
                                _FormatAction(
                                  tooltip: 'Bullet list',
                                  icon: Icons.format_list_bulleted_rounded,
                                  onPressed: () => _formatBody(
                                    prefix: '- ',
                                    prefixEachLine: true,
                                  ),
                                ),
                                _FormatAction(
                                  tooltip: 'Numbered list',
                                  icon: Icons.format_list_numbered_rounded,
                                  onPressed: () => _formatBody(
                                    prefix: '1. ',
                                    prefixEachLine: true,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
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
                              hint: 'Write your note. Select text, then choose a format.',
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

              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 18),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        key: const ValueKey('note_editor_cancel_button'),
                        onPressed: _requestClose,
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
                        onPressed: () => _save(),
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
      ),
    );
  }
}

class _CosmicSubjectPickerField extends StatefulWidget {
  const _CosmicSubjectPickerField({
    required this.fieldKey,
    required this.subjects,
    required this.selectedSubjectId,
    required this.onChanged,
  });

  final GlobalKey<FormFieldState<String>> fieldKey;
  final List<SubjectItem> subjects;
  final String? selectedSubjectId;
  final ValueChanged<String> onChanged;

  @override
  State<_CosmicSubjectPickerField> createState() =>
      _CosmicSubjectPickerFieldState();
}

class _CosmicSubjectPickerFieldState extends State<_CosmicSubjectPickerField> {
  final GlobalKey _triggerKey = GlobalKey();
  bool _isMenuOpen = false;

  SubjectItem? _subjectForId(String? id) {
    if (id == null) return null;
    for (final SubjectItem subject in widget.subjects) {
      if (subject.id == id) return subject;
    }
    return null;
  }

  Color _dotColorFor(SubjectItem subject) {
    return AppColors.subjectTags[subject.colorIndex % AppColors.subjectTags.length];
  }

  Future<void> _openSubjectMenu(FormFieldState<String> field) async {
    FocusScope.of(context).unfocus();

    Rect? triggerRect;
    final RenderObject? renderObject =
        _triggerKey.currentContext?.findRenderObject();
    if (renderObject is RenderBox && renderObject.hasSize) {
      final Offset topLeft = renderObject.localToGlobal(Offset.zero);
      triggerRect = topLeft & renderObject.size;
    }

    setState(() => _isMenuOpen = true);
    String? pickedId;
    try {
      pickedId = await showGeneralDialog<String>(
        context: context,
        barrierDismissible: true,
        barrierLabel: 'Dismiss subject menu',
        barrierColor: const Color(0xFF140933).withValues(alpha: 0.42),
        transitionDuration: const Duration(milliseconds: 240),
        pageBuilder: (
          BuildContext dialogContext,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
        ) {
          return _CosmicSubjectMenuDialog(
            subjects: widget.subjects,
            selectedSubjectId: widget.selectedSubjectId,
            triggerRect: triggerRect,
          );
        },
        transitionBuilder: (
          BuildContext dialogContext,
          Animation<double> animation,
          Animation<double> secondaryAnimation,
          Widget child,
        ) {
          final Animation<double> curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.94, end: 1.0).animate(curved),
              alignment: Alignment.topCenter,
              child: child,
            ),
          );
        },
      );
    } finally {
      if (mounted) {
        setState(() => _isMenuOpen = false);
      }
    }

    if (!mounted || pickedId == null) return;
    field.didChange(pickedId);
    if (field.hasError) {
      field.validate();
    }
    widget.onChanged(pickedId);
  }

  @override
  Widget build(BuildContext context) {
    final SubjectItem? selectedSubject = _subjectForId(widget.selectedSubjectId);

    return FormField<String>(
      key: widget.fieldKey,
      initialValue: widget.selectedSubjectId,
      validator: (String? value) {
        if (value == null || value.isEmpty) {
          return 'Select a subject';
        }
        return null;
      },
      builder: (FormFieldState<String> field) {
        final bool hasError = field.hasError;
        final BorderRadius radius = BorderRadius.circular(
          AppSpacing.radiusInput,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Material(
              key: _triggerKey,
              color: AppColors.softLavender,
              shape: RoundedRectangleBorder(
                borderRadius: radius,
                side: BorderSide(
                  color: hasError
                      ? AppColors.destructiveRed
                      : (_isMenuOpen
                            ? AppColors.primaryPurple
                            : AppColors.lavenderBorder),
                  width: (_isMenuOpen || hasError) ? 1.6 : 1.0,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: const ValueKey('note_subject_picker'),
                onTap: () => _openSubjectMenu(field),
                borderRadius: radius,
                child: SizedBox(
                  height: 54,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: <Widget>[
                        if (selectedSubject != null) ...<Widget>[
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: _dotColorFor(selectedSubject),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Text(
                            selectedSubject?.name ?? 'Select subject',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: selectedSubject != null
                                  ? AppColors.deepPlum
                                  : AppColors.mutedPlum.withValues(alpha: 0.75),
                              fontSize: 15,
                              fontWeight: selectedSubject != null
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        AnimatedRotation(
                          turns: _isMenuOpen ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          child: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: AppColors.primaryPurple,
                            size: 22,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (hasError) ...<Widget>[
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: 14),
                child: Text(
                  field.errorText!,
                  style: const TextStyle(
                    color: AppColors.destructiveRed,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _CosmicSubjectMenuDialog extends StatelessWidget {
  const _CosmicSubjectMenuDialog({
    required this.subjects,
    required this.selectedSubjectId,
    required this.triggerRect,
  });

  final List<SubjectItem> subjects;
  final String? selectedSubjectId;
  final Rect? triggerRect;

  @override
  Widget build(BuildContext context) {
    final MediaQueryData mq = MediaQuery.of(context);
    final Size screenSize = mq.size;
    final EdgeInsets safePadding = mq.padding;

    final double menuWidth = triggerRect != null
        ? math.max(triggerRect!.width, 220.0).clamp(220.0, screenSize.width - 40)
        : (screenSize.width - 48).clamp(240.0, 340.0);

    final double maxMenuHeight = math.min(
      290.0,
      screenSize.height - safePadding.top - safePadding.bottom - 48,
    );

    final Widget menuCard = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24.0),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppColors.cosmicGradientBottom.withValues(alpha: 0.24),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Material(
        key: const ValueKey('cosmic_subject_picker_menu'),
        color: AppColors.cardSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24.0),
          side: const BorderSide(color: AppColors.lavenderBorder, width: 1.4),
        ),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: menuWidth,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: maxMenuHeight),
            child: subjects.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20, vertical: 22),
                    child: Text(
                      'No subjects yet. Tap + Subject to create one.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.mutedPlum,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.all(10),
                    itemCount: subjects.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 4),
                    itemBuilder: (BuildContext context, int index) {
                      final SubjectItem subject = subjects[index];
                      final bool isSelected = subject.id == selectedSubjectId;
                      final Color dotColor = AppColors.subjectTags[
                          subject.colorIndex % AppColors.subjectTags.length];

                      return Material(
                        color: isSelected
                            ? AppColors.softLavender
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: ValueKey<String>('subject_option_${subject.id}'),
                          onTap: () => Navigator.of(context).pop(subject.id),
                          borderRadius: BorderRadius.circular(16),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              children: <Widget>[
                                Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    color: dotColor,
                                    shape: BoxShape.circle,
                                    boxShadow: <BoxShadow>[
                                      BoxShadow(
                                        color: dotColor.withValues(alpha: 0.35),
                                        blurRadius: 6,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    subject.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: AppColors.deepPlum,
                                      fontSize: 15,
                                      fontWeight: isSelected
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (isSelected) ...<Widget>[
                                  const SizedBox(width: 8),
                                  const Icon(
                                    Icons.check_rounded,
                                    color: AppColors.primaryPurple,
                                    size: 20,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
      ),
    );

    if (triggerRect == null) {
      return SafeArea(child: Center(child: menuCard));
    }

    final double left = triggerRect!.left.clamp(
      20.0,
      math.max(20.0, screenSize.width - menuWidth - 20.0),
    );
    final double preferredTop = triggerRect!.bottom + 8.0;
    final double maxTop = math.max(
      safePadding.top + 16.0,
      screenSize.height - safePadding.bottom - maxMenuHeight - 16.0,
    );
    final double top = preferredTop.clamp(safePadding.top + 16.0, maxTop);

    return Stack(
      children: <Widget>[
        Positioned(
          left: left,
          top: top,
          child: menuCard,
        ),
      ],
    );
  }
}

class _FormatAction extends StatelessWidget {
  const _FormatAction({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      visualDensity: VisualDensity.compact,
      color: AppColors.primaryPurple,
      icon: Icon(icon, size: 21),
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
