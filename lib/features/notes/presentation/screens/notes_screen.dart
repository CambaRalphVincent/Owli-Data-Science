import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/cosmic_widgets.dart';
import '../../domain/models/note_item.dart';
import '../widgets/new_subject_dialog.dart';
import 'note_editor_screen.dart';

/// Cosmic Purple Notes library matching `Notes_3.png`:
/// header + mascot badge, search bar + `+ New Note` pill, horizontal subject
/// filter pills + warm cream `+ Subject` pill, and straight (`0°`) white note
/// cards.
class NotesScreen extends StatefulWidget {
  const NotesScreen({
    super.key,
    this.initialSubjects,
    this.initialNotes,
    this.showBackground = true,
  });

  final List<SubjectItem>? initialSubjects;
  final List<NoteItem>? initialNotes;
  final bool showBackground;

  @override
  State<NotesScreen> createState() => NotesScreenState();
}

class NotesScreenState extends State<NotesScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _scrollOffsetNotifier = ValueNotifier<double>(0.0);

  late final List<SubjectItem> _subjects = List<SubjectItem>.of(
    widget.initialSubjects ?? _defaultSubjects(),
  );
  late final List<NoteItem> _notes = List<NoteItem>.of(
    widget.initialNotes ?? _defaultNotes(),
  );

  String? _selectedSubjectId;
  String _searchQuery = '';
  int _nextId = 100;

  static List<SubjectItem> _defaultSubjects() => const <SubjectItem>[
    SubjectItem(id: 'math', name: 'Math', colorIndex: 2),
    SubjectItem(id: 'automata', name: 'Automata', colorIndex: 0),
  ];

  static List<NoteItem> _defaultNotes() {
    final DateTime twoHoursAgo = DateTime.now().subtract(
      const Duration(hours: 2),
    );
    return <NoteItem>[
      NoteItem(
        id: 'note-1',
        subjectId: 'automata',
        title: 'DFA Introduction',
        body:
            'A DFA reads input one symbol at a time and moves between states using a transition function.',
        updatedAt: twoHoursAgo,
      ),
      NoteItem(
        id: 'note-2',
        subjectId: 'automata',
        title: 'NFA and e-NFA',
        body:
            'NFAs allow several transitions per symbol, and e-NFAs can also move without reading input.',
        updatedAt: twoHoursAgo,
      ),
      NoteItem(
        id: 'note-3',
        subjectId: 'math',
        title: 'Linear Algebra Basics',
        body:
            'Vectors, matrices, and linear transformations: the basics for solving systems of equations.',
        updatedAt: twoHoursAgo,
      ),
    ];
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _scrollOffsetNotifier.dispose();
    super.dispose();
  }

  SubjectItem? _subjectForId(String subjectId) {
    for (final SubjectItem subject in _subjects) {
      if (subject.id == subjectId) return subject;
    }
    return null;
  }

  Color _colorForSubject(SubjectItem? subject) {
    final int idx = subject?.colorIndex ?? 0;
    return AppColors.subjectTags[idx % AppColors.subjectTags.length];
  }

  /// Returns an unmodifiable snapshot of the user's currently saved notes
  /// for consumers like Quick Actions & Owli AI.
  List<NoteItem> get currentNotes => List<NoteItem>.unmodifiable(_notes);

  /// Opens the New Subject dialog from external triggers (e.g. Quick Actions).
  Future<void> openNewSubjectDialog() => _openNewSubjectDialog();

  /// Opens the New Note editor from external triggers (e.g. Quick Actions).
  Future<void> openNewNote() => _openNewNote();

  Future<SubjectItem?> _createSubjectViaDialog({bool selectAfter = true}) async {
    final SubjectDraft? draft = await showNewSubjectDialog(context);
    if (!mounted || draft == null) return null;

    // TODO(data): replace local append with Firestore subject creation.
    final SubjectItem created = SubjectItem(
      id: 'subject-${_nextId++}',
      name: draft.name,
      colorIndex: draft.colorIndex,
    );
    setState(() {
      _subjects.add(created);
      if (selectAfter) {
        _selectedSubjectId = created.id;
      }
    });
    return created;
  }

  Future<void> _openNewSubjectDialog() async {
    await _createSubjectViaDialog(selectAfter: true);
  }

  Future<void> _openNewNote() async {
    if (_subjects.isEmpty) {
      await _openNewSubjectDialog();
      if (!mounted || _subjects.isEmpty) return;
    }

    final NoteEditorResult? result = await Navigator.of(context)
        .push<NoteEditorResult>(
          MaterialPageRoute<NoteEditorResult>(
            builder: (_) => NoteEditorScreen(
              subjects: _subjects,
              initialSubjectId: _selectedSubjectId,
              onCreateSubject: () =>
                  _createSubjectViaDialog(selectAfter: false),
            ),
          ),
        );

    if (!mounted || result == null) return;
    if (result.action == NoteEditorAction.saved) {
      // TODO(data): replace local insert with Firestore note creation.
      setState(() {
        for (final SubjectItem subject in result.createdSubjects) {
          if (!_subjects.any((SubjectItem s) => s.id == subject.id)) {
            _subjects.add(subject);
          }
        }
        _notes.insert(
          0,
          NoteItem(
            id: 'note-${_nextId++}',
            subjectId: result.subjectId!,
            title: result.title!,
            body: result.body!,
            updatedAt: DateTime.now(),
          ),
        );
      });
    }
  }

  Future<void> _openEditNote(NoteItem note) async {
    final NoteEditorResult? result = await Navigator.of(context)
        .push<NoteEditorResult>(
          MaterialPageRoute<NoteEditorResult>(
            builder: (_) => NoteEditorScreen(
              subjects: _subjects,
              initialNote: note,
              onCreateSubject: () =>
                  _createSubjectViaDialog(selectAfter: false),
            ),
          ),
        );

    if (!mounted || result == null) return;
    setState(() {
      for (final SubjectItem subject in result.createdSubjects) {
        if (!_subjects.any((SubjectItem s) => s.id == subject.id)) {
          _subjects.add(subject);
        }
      }
      if (result.action == NoteEditorAction.deleted) {
        _notes.removeWhere((NoteItem item) => item.id == note.id);
      } else if (result.action == NoteEditorAction.saved) {
        final int index = _notes.indexWhere(
          (NoteItem item) => item.id == note.id,
        );
        if (index != -1) {
          _notes[index] = note.copyWith(
            subjectId: result.subjectId,
            title: result.title,
            body: result.body,
            updatedAt: DateTime.now(),
          );
        }
      }
    });
  }

  Future<void> _deleteNoteFromMenu(NoteItem note) async {
    final bool? confirmed = await showCosmicConfirmDialog(
      context,
      title: 'Delete note?',
      message: 'Delete "${note.title}"?',
    );

    if (!mounted || confirmed != true) return;
    // TODO(data): delete note from Firestore under users/{uid}/notes/{noteId}.
    setState(() {
      _notes.removeWhere((NoteItem item) => item.id == note.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final String query = _searchQuery.trim().toLowerCase();

    final List<NoteItem> filteredNotes = _notes.where((NoteItem note) {
      final bool matchesSubject =
          _selectedSubjectId == null || note.subjectId == _selectedSubjectId;
      final bool matchesQuery =
          query.isEmpty ||
          note.title.toLowerCase().contains(query) ||
          note.body.toLowerCase().contains(query);
      return matchesSubject && matchesQuery;
    }).toList();

    final Widget scaffold = Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: false,
      body: SafeArea(
        top: true,
        bottom: false,
        child: NotificationListener<ScrollNotification>(
          onNotification: (ScrollNotification notification) {
            if (widget.showBackground &&
                notification.metrics.axis == Axis.vertical) {
              final double next = notification.metrics.pixels;
              if (_scrollOffsetNotifier.value != next) {
                _scrollOffsetNotifier.value = next;
              }
            }
            return false;
          },
          child: ListView(
            controller: _scrollController,
            primary: false,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 116),
            children: <Widget>[
              const _NotesHeader(),
              const SizedBox(height: 16),

              // Search bar + "+ New Note" pill button row.
              Row(
                children: <Widget>[
                  Expanded(
                    child: Container(
                      height: 50,
                      decoration: BoxDecoration(
                        color: AppColors.cardSurface,
                        borderRadius: BorderRadius.circular(
                          AppSpacing.radiusPill,
                        ),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: AppColors.cosmicGradientBottom.withValues(
                              alpha: 0.22,
                            ),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: TextField(
                        key: const ValueKey('notes_search_field'),
                        controller: _searchController,
                        onChanged: (String value) {
                          setState(() => _searchQuery = value);
                        },
                        style: const TextStyle(
                          color: AppColors.deepPlum,
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: InputDecoration(
                          hintText: 'Search notes',
                          hintStyle: const TextStyle(
                            color: AppColors.mutedPlum,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w500,
                          ),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            color: AppColors.primaryPurple,
                            size: 20,
                          ),
                          suffixIcon: _searchQuery.isEmpty
                              ? null
                              : IconButton(
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _searchQuery = '');
                                  },
                                  icon: const Icon(
                                    Icons.close_rounded,
                                    color: AppColors.mutedPlum,
                                    size: 18,
                                  ),
                                ),
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    key: const ValueKey('notes_new_note_button'),
                    onPressed: _openNewNote,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryPurple,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 50),
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      shape: const StadiumBorder(),
                      elevation: 4,
                      shadowColor: AppColors.primaryPurple.withValues(
                        alpha: 0.45,
                      ),
                    ),
                    child: const Text(
                      '+ New Note',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Horizontal subject filter chips + warm cream "+ Subject" pill.
              // TODO(data): stream subjects from users/{uid}/subjects.
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    _SubjectFilterPill(
                      label: 'All Subjects',
                      selected: _selectedSubjectId == null,
                      onTap: () => setState(() => _selectedSubjectId = null),
                    ),
                    ..._subjects.map((SubjectItem subject) {
                      return Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: _SubjectFilterPill(
                          label: subject.name,
                          selected: _selectedSubjectId == subject.id,
                          onTap: () =>
                              setState(() => _selectedSubjectId = subject.id),
                        ),
                      );
                    }),
                    const SizedBox(width: 8),
                    Material(
                      color: AppColors.warmCream,
                      borderRadius: BorderRadius.circular(
                        AppSpacing.radiusPill,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: const ValueKey('notes_add_subject_button'),
                        onTap: _openNewSubjectDialog,
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 11,
                          ),
                          child: Text(
                            '+ Subject',
                            style: TextStyle(
                              color: AppColors.warmCreamForeground,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // TODO(data): stream notes from users/{uid}/notes.
              if (filteredNotes.isEmpty)
                CosmicCard(
                  showBackPlate: false,
                  borderRadius: 24,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 32,
                  ),
                  child: Column(
                    children: <Widget>[
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: AppColors.softLavender,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: const Icon(
                          Icons.description_outlined,
                          size: 28,
                          color: AppColors.primaryPurple,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _notes.isEmpty ? 'No notes yet' : 'No matching notes',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.deepPlum,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _notes.isEmpty
                            ? 'Tap + New Note to write your first study note.'
                            : 'Try another search term or subject filter.',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.mutedPlum,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...List<Widget>.generate(
                  filteredNotes.length,
                  (int index) => _buildNoteCard(filteredNotes[index], index),
                ),
            ],
          ),
        ),
      ),
    );

    if (!widget.showBackground) {
      return scaffold;
    }

    return ValueListenableBuilder<double>(
      valueListenable: _scrollOffsetNotifier,
      builder: (BuildContext context, double scrollOffset, Widget? child) {
        return CosmicBackground(
          scrollOffset: scrollOffset,
          child: child!,
        );
      },
      child: scaffold,
    );
  }

  Widget _buildNoteCard(NoteItem note, int index) {
    final SubjectItem? subject = _subjectForId(note.subjectId);
    final Color tagColor = _colorForSubject(subject);
    final bool isWarmGold = tagColor == AppColors.goldAccent;
    final Color pillBg = isWarmGold
        ? AppColors.warmCream
        : tagColor.withValues(alpha: 0.14);
    final Color pillFg = isWarmGold
        ? AppColors.warmCreamForeground
        : (tagColor == AppColors.lavenderBackPlate
              ? AppColors.primaryPurple
              : (tagColor == AppColors.cosmicAqua
                    ? const Color(0xFF0B7285)
                    : AppColors.primaryPurple));

    return CosmicEntrance(
      key: ValueKey<String>('note_entrance_${note.id}'),
      index: index,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: CosmicCard(
        showBackPlate: false,
        borderRadius: 24,
        padding: const EdgeInsets.fromLTRB(18, 14, 12, 16),
        onTap: () => _openEditNote(note),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: pillBg,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusPill),
                  ),
                  child: Text(
                    subject?.name ?? 'Subject',
                    style: TextStyle(
                      color: pillFg,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Spacer(),
                PopupMenuButton<String>(
                  tooltip: 'Note actions',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  icon: const Icon(
                    Icons.more_horiz_rounded,
                    color: AppColors.primaryPurple,
                  ),
                  color: AppColors.cardSurface,
                  elevation: 8,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                    side: const BorderSide(
                      color: AppColors.lavenderBorder,
                      width: 1.4,
                    ),
                  ),
                  onSelected: (String value) {
                    if (value == 'edit') {
                      _openEditNote(note);
                    } else if (value == 'delete') {
                      _deleteNoteFromMenu(note);
                    }
                  },
                  itemBuilder: (_) => const <PopupMenuEntry<String>>[
                    PopupMenuItem<String>(
                      value: 'edit',
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.edit_outlined,
                            size: 18,
                            color: AppColors.primaryPurple,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Edit',
                            style: TextStyle(
                              color: AppColors.deepPlum,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    PopupMenuItem<String>(
                      value: 'delete',
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: AppColors.destructiveRed,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Delete',
                            style: TextStyle(
                              color: AppColors.destructiveRed,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text(
                note.title,
                style: const TextStyle(
                  color: AppColors.deepPlum,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text(
                note.body,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.mutedPlum,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Last edited: ${note.formattedLastEdited()}',
                  style: TextStyle(
                    color: AppColors.mutedPlum.withValues(alpha: 0.85),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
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
}

class _NotesHeader extends StatelessWidget {
  const _NotesHeader();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        const Expanded(
          child: Text(
            'Your Little\nLibrary',
            style: TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w800,
              height: 1.15,
              letterSpacing: -0.4,
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 126,
          height: 112,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: const <Widget>[
              OwliMascotBadge.header(),
              Positioned(
                left: -12,
                top: 8,
                child: _NotesHeaderPill(
                  label: 'Keep it up!',
                  dotColor: AppColors.goldAccent,
                  tiltDegrees: -3.0,
                ),
              ),
              Positioned(
                right: -2,
                bottom: 4,
                child: _NotesHeaderPill(
                  label: 'Time to study',
                  dotColor: AppColors.cosmicAqua,
                  tiltDegrees: 3.0,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NotesHeaderPill extends StatelessWidget {
  const _NotesHeaderPill({
    required this.label,
    required this.dotColor,
    required this.tiltDegrees,
  });

  final String label;
  final Color dotColor;
  final double tiltDegrees;

  @override
  Widget build(BuildContext context) {
    return Transform.scale(
      scale: 0.72,
      child: FloatingTagPill(
        label: label,
        dotColor: dotColor,
        tiltDegrees: tiltDegrees,
      ),
    );
  }
}

class _SubjectFilterPill extends StatelessWidget {
  const _SubjectFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.cardSurface : const Color(0xFF5628B0),
      shape: StadiumBorder(
        side: BorderSide(
          color: selected
              ? Colors.transparent
              : AppColors.lavenderBackPlate.withValues(alpha: 0.65),
          width: 1.2,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? AppColors.deepPlum : Colors.white,
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
