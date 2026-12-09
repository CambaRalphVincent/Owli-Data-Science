import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/cosmic_widgets.dart';
import '../../data/notes_repository.dart';
import '../../data/services/firebase_pdf_note_generator_service.dart';
import '../../data/services/docx_text_extractor.dart';
import '../../data/services/image_ocr_service.dart';
import '../../data/services/scanned_pdf_ocr_service.dart';
import '../../domain/models/note_item.dart';
import '../../domain/services/pdf_note_generator_service.dart';
import '../widgets/new_subject_dialog.dart';
import 'note_editor_screen.dart';

String _notePreviewText(String body) {
  return body
      .replaceAll(RegExp(r'^[ ]{0,3}#{1,6}[ ]+', multiLine: true), '')
      .replaceAll(RegExp(r'^[ ]*[-*+][ ]+', multiLine: true), '')
      .replaceAll(RegExp(r'^[ ]*[0-9]+[.][ ]+', multiLine: true), '')
      .replaceAll('**', '')
      .replaceAll('==', '')
      .replaceAll(String.fromCharCode(96), '')
      .replaceAll('*', '');
}

enum _NotesView { active, archived, trash }

/// Cosmic Purple Notes library: header + mascot badge, search bar,
/// subject filter pills, and note cards.
class NotesScreen extends StatefulWidget {
  const NotesScreen({
    super.key,
    this.initialSubjects,
    this.initialNotes,
    this.showBackground = true,
    this.repository,
    this.pdfNoteGeneratorService,
  });

  final List<SubjectItem>? initialSubjects;
  final List<NoteItem>? initialNotes;
  final bool showBackground;
  final NotesRepository? repository;
  final PdfNoteGeneratorService? pdfNoteGeneratorService;

  @override
  State<NotesScreen> createState() => NotesScreenState();
}

class NotesScreenState extends State<NotesScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _scrollOffsetNotifier = ValueNotifier<double>(0.0);

  late final List<SubjectItem> _subjects = List<SubjectItem>.of(
    widget.initialSubjects ?? (widget.repository == null ? _defaultSubjects() : const <SubjectItem>[]),
  );
  late final List<NoteItem> _notes = List<NoteItem>.of(
    widget.initialNotes ?? (widget.repository == null ? _defaultNotes() : const <NoteItem>[]),
  );

  String? _selectedSubjectId;
  _NotesView _notesView = _NotesView.active;
  String _searchQuery = '';
  int _nextId = 100;
  StreamSubscription<List<SubjectItem>>? _subjectsSubscription;
  StreamSubscription<List<NoteItem>>? _notesSubscription;

  @override
  void initState() {
    super.initState();
    if (widget.repository != null) _subscribeToBackend();
  }

  void _subscribeToBackend() {
    unawaited(
      widget.repository!.purgeExpiredTrash().catchError((Object error) {
        debugPrint('Trash cleanup failed: ${error.runtimeType}');
      }),
    );
    try {
      _subjectsSubscription = widget.repository!.watchSubjects().listen(
        (subjects) {
          if (!mounted) return;
          setState(() {
            _subjects..clear()..addAll(subjects);
            if (_selectedSubjectId != null &&
                !_subjects.any((subject) => subject.id == _selectedSubjectId)) {
              _selectedSubjectId = null;
            }
          });
        },
        onError: (Object error) {
          if (mounted) _showSyncError(error);
        },
      );
      _notesSubscription = widget.repository!.watchNotes().listen(
        (notes) {
          if (!mounted) return;
          setState(() {
            _notes..clear()..addAll(notes);
          });
        },
        onError: (Object error) {
          if (mounted) _showSyncError(error);
        },
      );
    } catch (error) {
      _showDataError(error);
    }
  }

  bool _isSyncing = true;

  Future<void> stopSyncing() async {
    _isSyncing = false;
    final subjectsSubscription = _subjectsSubscription;
    final notesSubscription = _notesSubscription;
    _subjectsSubscription = null;
    _notesSubscription = null;
    await Future.wait<void>(<Future<void>>[
      if (subjectsSubscription != null) subjectsSubscription.cancel(),
      if (notesSubscription != null) notesSubscription.cancel(),
    ]);
  }

  void _showDataError(Object error) {
    if (!_isSyncing) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Could not save note data: $error')),
    );
  }

  void _showSyncError(Object error) {
    if (!_isSyncing) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Could not sync notes: $error'),
        action: SnackBarAction(
          label: 'Retry',
          onPressed: () => _retryBackendSync(),
        ),
      ),
    );
  }

  Future<void> _retryBackendSync() async {
    final subjectsSubscription = _subjectsSubscription;
    final notesSubscription = _notesSubscription;
    _subjectsSubscription = null;
    _notesSubscription = null;
    await Future.wait<void>(<Future<void>>[
      if (subjectsSubscription != null) subjectsSubscription.cancel(),
      if (notesSubscription != null) notesSubscription.cancel(),
    ]);
    if (!mounted) return;
    _isSyncing = true;
    _subscribeToBackend();
  }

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
    _subjectsSubscription?.cancel();
    _notesSubscription?.cancel();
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

    final SubjectItem created;
    try {
      created = widget.repository == null
          ? SubjectItem(id: 'subject-${_nextId++}', name: draft.name, colorIndex: draft.colorIndex)
          : await widget.repository!.createSubject(name: draft.name, colorIndex: draft.colorIndex);
    } catch (error) {
      if (mounted) _showDataError(error);
      return null;
    }
    setState(() {
      if (!_subjects.any((subject) => subject.id == created.id)) {
        _subjects.add(created);
      }
      if (selectAfter) {
        _selectedSubjectId = created.id;
      }
    });
    return created;
  }

  Future<void> _handleSubjectAction(
    SubjectItem subject,
    String action,
  ) async {
    if (action == 'edit') {
      final draft = await showNewSubjectDialog(
        context,
        initialName: subject.name,
        initialColorIndex: subject.colorIndex,
      );
      if (!mounted || draft == null) return;
      try {
        await widget.repository?.updateSubject(
          subjectId: subject.id,
          name: draft.name,
          colorIndex: draft.colorIndex,
        );
        if (!mounted) return;
        final index = _subjects.indexWhere((item) => item.id == subject.id);
        if (index != -1) {
          setState(() {
            _subjects[index] = SubjectItem(
              id: subject.id,
              name: draft.name,
              colorIndex: draft.colorIndex,
            );
          });
        }
      } catch (error) {
        if (mounted) _showDataError(error);
      }
      return;
    }

    if (action != 'delete') return;
    final confirmed = await showCosmicConfirmDialog(
      context,
      title: 'Delete subject?',
      message: 'Delete "${subject.name}"? Notes must be moved or deleted first.',
    );
    if (!mounted || confirmed != true) return;
    if (_notes.any((note) => note.subjectId == subject.id)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Move or delete this subject’s notes before deleting it.'),
        ),
      );
      return;
    }
    try {
      await widget.repository?.deleteSubject(subject.id);
      if (!mounted) return;
      setState(() {
        _subjects.removeWhere((item) => item.id == subject.id);
        if (_selectedSubjectId == subject.id) _selectedSubjectId = null;
      });
    } catch (error) {
      if (mounted) _showDataError(error);
    }
  }

  Future<void> _openNewSubjectDialog() async {
    await _createSubjectViaDialog(selectAfter: true);
  }

  Future<void> _openNewNote({String? initialTitle, String? initialBody}) async {
    if (_subjects.isEmpty) {
      await _openNewSubjectDialog();
      if (!mounted || _subjects.isEmpty) return;
    }

    final NoteEditorResult? result = await Navigator.of(context)
        .push<NoteEditorResult>(
          MaterialPageRoute<NoteEditorResult>(
            builder: (_) => NoteEditorScreen(
              subjects: _subjects,
              initialTitle: initialTitle,
              initialBody: initialBody,
              initialSubjectId: _selectedSubjectId,
              onCreateSubject: () =>
                  _createSubjectViaDialog(selectAfter: false),
            ),
          ),
        );

    if (!mounted || result == null) return;
    if (result.action == NoteEditorAction.saved) {
      String id = 'note-${_nextId++}';
      try {
        if (widget.repository != null) {
          id = await widget.repository!.createNote(
            subjectId: result.subjectId!,
            title: result.title!,
            body: result.body!,
            tags: result.tags,
          );
        }
      } catch (error) {
        if (mounted) _showDataError(error);
        return;
      }
      if (!mounted) return;
      setState(() {
        for (final SubjectItem subject in result.createdSubjects) {
          if (!_subjects.any((SubjectItem s) => s.id == subject.id)) {
            _subjects.add(subject);
          }
        }
        _notes.removeWhere((note) => note.id == id);
        _notes.insert(
          0,
          NoteItem(
            id: id,
            subjectId: result.subjectId!,
            title: result.title!,
            body: result.body!,
            tags: result.tags,
            updatedAt: DateTime.now(),
          ),
        );
      });
    }
  }

  Future<void> _importTextFile() async {
    try {
      final PlatformFile? file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: <String>['txt'],
      );
      if (file == null) return;

      final int? byteLength = file.lengthSync() ?? await file.length();
      if (byteLength != null && byteLength > 2 * 1024 * 1024) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Text files must be 2 MB or smaller.')),
          );
        }
        return;
      }

      final String body = utf8.decode(
        await file.readAsBytes(),
        allowMalformed: true,
      ).trim();
      if (body.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('This text file is empty.')),
          );
        }
        return;
      }
      final String title = file.name.replaceFirst(
        RegExp(r'\.txt$', caseSensitive: false),
        '',
      );
      if (mounted) {
        await _openNewNote(initialTitle: title, initialBody: body);
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not import this text file. Try another .txt file.'),
        ),
      );
    }
  }

  Future<void> _importDocxFile() async {
    try {
      final PlatformFile? file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: <String>['docx'],
      );
      if (file == null || !mounted) return;

      final int? byteLength = file.lengthSync() ?? await file.length();
      if (!mounted) return;
      if (byteLength != null && byteLength > DocxTextExtractor.maxInputBytes) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose a DOCX file smaller than 5 MB.')),
        );
        return;
      }
      final Uint8List bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.length > DocxTextExtractor.maxInputBytes) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose a DOCX file smaller than 5 MB.')),
        );
        return;
      }
      final String body = await compute(
        DocxTextExtractor.extract,
        bytes,
        debugLabel: 'DOCX text import',
      );
      if (!mounted) return;
      if (body.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No readable text was found in this DOCX.')),
        );
        return;
      }
      final String title = file.name.replaceFirst(
        RegExp(r'\.docx$', caseSensitive: false),
        '',
      );
      await _openNewNote(initialTitle: title, initialBody: body);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not import this DOCX. Try a valid Word document.'),
        ),
      );
    }
  }

  Future<void> _importImageWithOcr() async {
    try {
      final PlatformFile? file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: <String>['jpg', 'jpeg', 'png', 'webp', 'bmp'],
      );
      if (file == null || !mounted) return;

      final int? byteLength = file.lengthSync() ?? await file.length();
      if (!mounted) return;
      if (byteLength != null && byteLength > ImageOcrService.maxImageBytes) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose an image smaller than 12 MB.')),
        );
        return;
      }
      final String? imagePath = file.path;
      if (imagePath == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not access the selected image.')),
        );
        return;
      }

      final String body = await const ImageOcrService().extractText(imagePath);
      if (!mounted) return;
      if (body.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No readable text was found in this image.')),
        );
        return;
      }
      final String title = file.name.replaceFirst(
        RegExp(r'[.](jpg|jpeg|png|webp|bmp)$', caseSensitive: false),
        '',
      );
      await _openNewNote(initialTitle: title, initialBody: body);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not read text from this image. Try a clearer image.'),
        ),
      );
    }
  }

  Future<void> _importScannedPdfWithOcr() async {
    bool progressDialogOpen = false;
    try {
      final PlatformFile? file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: <String>['pdf'],
      );
      if (file == null || !mounted) return;
      final int? byteLength = file.lengthSync() ?? await file.length();
      if (!mounted) return;
      if (byteLength != null && byteLength > 12 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose a PDF smaller than 12 MB.')),
        );
        return;
      }
      final String? path = file.path;
      if (path == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not access this PDF file.')),
        );
        return;
      }
      unawaited(
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext dialogContext) => PopScope(
            canPop: false,
            child: AlertDialog(
              title: const Text('Reading scanned PDF'),
              content: const Row(
                children: <Widget>[
                  CircularProgressIndicator(),
                  SizedBox(width: 16),
                  Expanded(child: Text('Text stays on this device.')),
                ],
              ),
            ),
          ),
        ),
      );
      progressDialogOpen = true;
      final String body = await const ScannedPdfOcrService().extractText(path);
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      progressDialogOpen = false;
      final String title = file.name.replaceFirst(RegExp(r'[.]pdf$', caseSensitive: false), '');
      await _openNewNote(initialTitle: title, initialBody: body);
    } catch (_) {
      if (!mounted) return;
      if (progressDialogOpen) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not extract text from this PDF. Try a clearer scan with fewer pages.')),
      );
    }
  }

  Future<void> _importPdfWithAi() async {
    bool progressDialogOpen = false;
    try {
      final PlatformFile? file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: <String>['pdf'],
      );
      if (file == null || !mounted) return;

      final int? byteLength = file.lengthSync() ?? await file.length();
      if (!mounted) return;
      if (byteLength != null &&
          byteLength > FirebasePdfNoteGeneratorService.maxPdfBytes) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose a PDF smaller than 12 MB.')),
        );
        return;
      }
      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) => AlertDialog(
          title: const Text('Send PDF to AI?'),
          content: const Text(
            'The PDF will be sent to Firebase AI to create an editable note draft. Continue only if you are comfortable processing this document with AI.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Continue'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      final Uint8List bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.length > FirebasePdfNoteGeneratorService.maxPdfBytes) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Choose a PDF smaller than 12 MB.')),
        );
        return;
      }

      unawaited(
        showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (BuildContext dialogContext) => PopScope(
            canPop: false,
            child: AlertDialog(
              title: const Text('Creating note from PDF'),
              content: const Row(
                children: <Widget>[
                  CircularProgressIndicator(),
                  SizedBox(width: 16),
                  Expanded(child: Text('AI is reading the document…')),
                ],
              ),
            ),
          ),
        ),
      );
      progressDialogOpen = true;

      final PdfNoteGeneratorService generator =
          widget.pdfNoteGeneratorService ??
              FirebasePdfNoteGeneratorService();
      final GeneratedNoteDraft draft = await generator.generateNote(
        pdfBytes: bytes,
        fileName: file.name,
      );
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      progressDialogOpen = false;
      await _openNewNote(
        initialTitle: draft.title,
        initialBody: draft.body,
      );
    } catch (_) {
      if (!mounted) return;
      if (progressDialogOpen) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not create a note from this PDF. Check your connection, email verification, and Firebase AI setup.',
          ),
        ),
      );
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
    DateTime? purgeAt;
    try {
      if (result.action == NoteEditorAction.deleted) {
        purgeAt = widget.repository == null
            ? DateTime.now().toUtc().add(const Duration(days: 30))
            : await widget.repository!.moveNoteToTrash(note.id);
      } else if (result.action == NoteEditorAction.saved &&
          widget.repository != null) {
        await widget.repository!.updateNote(
          noteId: note.id,
          subjectId: result.subjectId!,
          title: result.title!,
          body: result.body!,
          tags: result.tags,
        );
      }
    } catch (error) {
      if (mounted) _showDataError(error);
      return;
    }
    if (!mounted) return;
    setState(() {
      for (final SubjectItem subject in result.createdSubjects) {
        if (!_subjects.any((SubjectItem s) => s.id == subject.id)) {
          _subjects.add(subject);
        }
      }
      final int index = _notes.indexWhere(
        (NoteItem item) => item.id == note.id,
      );
      if (result.action == NoteEditorAction.deleted && index != -1) {
        _notes[index] = note.copyWith(
          isArchived: false,
          deletedAt: DateTime.now().toUtc(),
          purgeAt: purgeAt,
          updatedAt: DateTime.now(),
        );
      } else if (result.action == NoteEditorAction.saved && index != -1) {
        _notes[index] = note.copyWith(
          subjectId: result.subjectId,
          title: result.title,
          body: result.body,
          tags: result.tags,
          updatedAt: DateTime.now(),
        );
      }
    });
  }

  Future<void> _deleteNoteFromMenu(NoteItem note) async {
    final bool? confirmed = await showCosmicConfirmDialog(
      context,
      title: 'Move note to Trash?',
      message: 'You can restore this note for 30 days.',
    );
    if (!mounted || confirmed != true) return;
    try {
      final DateTime purgeAt = widget.repository == null
          ? DateTime.now().toUtc().add(const Duration(days: 30))
          : await widget.repository!.moveNoteToTrash(note.id);
      if (!mounted) return;
      _replaceNote(
        note,
        note.copyWith(
          isArchived: false,
          deletedAt: DateTime.now().toUtc(),
          purgeAt: purgeAt,
          updatedAt: DateTime.now(),
        ),
      );
    } catch (error) {
      if (mounted) _showDataError(error);
    }
  }

  Future<void> _archiveNote(NoteItem note, bool archived) async {
    try {
      await widget.repository?.archiveNote(noteId: note.id, archived: archived);
      if (!mounted) return;
      _replaceNote(
        note,
        note.copyWith(isArchived: archived, updatedAt: DateTime.now()),
      );
    } catch (error) {
      if (mounted) _showDataError(error);
    }
  }

  Future<void> _restoreNote(NoteItem note) async {
    try {
      await widget.repository?.restoreNote(note.id);
      if (!mounted) return;
      _replaceNote(
        note,
        note.copyWith(
          isArchived: false,
          clearDeletedAt: true,
          clearPurgeAt: true,
          updatedAt: DateTime.now(),
        ),
      );
    } catch (error) {
      if (mounted) _showDataError(error);
    }
  }

  Future<void> _deleteNotePermanently(NoteItem note) async {
    final bool? confirmed = await showCosmicConfirmDialog(
      context,
      title: 'Delete permanently?',
      message: 'This note cannot be recovered after permanent deletion.',
    );
    if (!mounted || confirmed != true) return;
    try {
      await widget.repository?.deleteNote(note.id);
      if (mounted) setState(() => _notes.removeWhere((item) => item.id == note.id));
    } catch (error) {
      if (mounted) _showDataError(error);
    }
  }

  void _replaceNote(NoteItem original, NoteItem replacement) {
    final int index = _notes.indexWhere((item) => item.id == original.id);
    if (index != -1) {
      setState(() => _notes[index] = replacement);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String query = _searchQuery.trim().toLowerCase();
    final SubjectItem? selectedSubject = _selectedSubjectId == null
        ? null
        : _subjectForId(_selectedSubjectId!);

    final List<NoteItem> filteredNotes = _notes.where((NoteItem note) {
      final SubjectItem? subject = _subjectForId(note.subjectId);
      final bool matchesSubject =
          _selectedSubjectId == null || note.subjectId == _selectedSubjectId;
      final bool matchesView = switch (_notesView) {
        _NotesView.active => !note.isInTrash && !note.isArchived,
        _NotesView.archived => !note.isInTrash && note.isArchived,
        _NotesView.trash => note.isInTrash,
      };
      final bool matchesQuery =
          query.isEmpty ||
          note.title.toLowerCase().contains(query) ||
          note.body.toLowerCase().contains(query) ||
          note.tags.any((String tag) => tag.toLowerCase().contains(query)) ||
          (subject?.name.toLowerCase().contains(query) ?? false);
      return matchesSubject && matchesView && matchesQuery;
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
                  PopupMenuButton<String>(
                    tooltip: 'Import note',
                    onSelected: (String value) {
                      if (value == 'txt') {
                        unawaited(_importTextFile());
                      } else if (value == 'docx') {
                        unawaited(_importDocxFile());
                      } else if (value == 'image_ocr') {
                        unawaited(_importImageWithOcr());
                      } else if (value == 'pdf_ocr') {
                        unawaited(_importScannedPdfWithOcr());
                      } else {
                        unawaited(_importPdfWithAi());
                      }
                    },
                    itemBuilder: (BuildContext context) =>
                        <PopupMenuEntry<String>>[
                      const PopupMenuItem<String>(
                        value: 'txt',
                        child: Text('Import .txt file'),
                      ),
                      const PopupMenuItem<String>(
                        value: 'docx',
                        child: Text('Import .docx file'),
                      ),
                      const PopupMenuItem<String>(
                        value: 'pdf',
                        child: Text('Create note from PDF with AI'),
                      ),
                      const PopupMenuItem<String>(
                        value: 'pdf_ocr',
                        child: Text('Extract text from scanned PDF (OCR)'),
                      ),
                      const PopupMenuItem<String>(
                        value: 'image_ocr',
                        child: Text('Extract text from image (OCR)'),
                      ),
                    ],
                    icon: const Icon(
                      Icons.file_open_outlined,
                      color: AppColors.primaryPurple,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Subject list loaded from the signed-in user's Firestore data.
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    _SubjectFilterPill(
                      label: 'All Subjects',
                      selected: _selectedSubjectId == null,
                      onTap: () => setState(() => _selectedSubjectId = null),
                    ),
                    PopupMenuButton<String>(
                      enabled: selectedSubject != null,
                      tooltip: selectedSubject == null
                          ? 'Select a subject to edit or delete it'
                          : 'Selected subject actions',
                      onSelected: (String action) {
                        final SubjectItem? subject = selectedSubject;
                        if (subject != null) {
                          _handleSubjectAction(subject, action);
                        }
                      },
                      itemBuilder: (_) => const <PopupMenuEntry<String>>[
                        PopupMenuItem<String>(
                          value: 'edit',
                          child: Text('Edit selected subject'),
                        ),
                        PopupMenuItem<String>(
                          value: 'delete',
                          child: Text('Delete selected subject'),
                        ),
                      ],
                      icon: const Icon(
                        Icons.more_vert_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      color: AppColors.cardSurface,
                    ),
                    ..._subjects.map((SubjectItem subject) {
                      return Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            _SubjectFilterPill(
                              label: subject.name,
                              selected: _selectedSubjectId == subject.id,
                              onTap: () => setState(
                                () => _selectedSubjectId = subject.id,
                              ),
                            ),

                          ],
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
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                children: <Widget>[
                  _SubjectFilterPill(
                    label: 'Notes',
                    selected: _notesView == _NotesView.active,
                    onTap: () => setState(() => _notesView = _NotesView.active),
                  ),
                  _SubjectFilterPill(
                    label: 'Archive',
                    selected: _notesView == _NotesView.archived,
                    onTap: () =>
                        setState(() => _notesView = _NotesView.archived),
                  ),
                  _SubjectFilterPill(
                    label: 'Trash',
                    selected: _notesView == _NotesView.trash,
                    onTap: () => setState(() => _notesView = _NotesView.trash),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Notes list loaded from the signed-in user's Firestore data.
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
                      CosmicIconBadge(
                        icon: Icons.description_outlined,
                        tone: CosmicBadgeTone.violet,
                        size: 56,
                        iconSize: 28,
                        borderRadius: BorderRadius.circular(18),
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
                _buildAdaptiveNoteGrid(filteredNotes),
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

  Widget _buildAdaptiveNoteGrid(List<NoteItem> notes) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final int columns = constraints.maxWidth >= 980
            ? 3
            : constraints.maxWidth >= 620
                ? 2
                : 1;
        const double spacing = 12;
        final double itemWidth =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: 2,
          children: <Widget>[
            for (int index = 0; index < notes.length; index++)
              SizedBox(
                width: itemWidth,
                child: _buildNoteCard(notes[index], index),
              ),
          ],
        );
      },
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
        onTap: note.isInTrash ? null : () => _openEditNote(note),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                CosmicIconBadge(
                  icon: Icons.description_outlined,
                  accentColor: tagColor,
                  size: 38,
                  iconSize: 19,
                  borderRadius: BorderRadius.circular(12),
                ),
                const SizedBox(width: 10),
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
                    } else if (value == 'archive') {
                      _archiveNote(note, true);
                    } else if (value == 'unarchive') {
                      _archiveNote(note, false);
                    } else if (value == 'trash') {
                      _deleteNoteFromMenu(note);
                    } else if (value == 'restore') {
                      _restoreNote(note);
                    } else if (value == 'delete_permanently') {
                      _deleteNotePermanently(note);
                    }
                  },
                  itemBuilder: (_) => <PopupMenuEntry<String>>[
                    if (note.isInTrash) ...<PopupMenuEntry<String>>[
                      const PopupMenuItem<String>(
                        value: 'restore',
                        child: Text('Restore note'),
                      ),
                      const PopupMenuItem<String>(
                        value: 'delete_permanently',
                        child: Text('Delete permanently'),
                      ),
                    ] else ...<PopupMenuEntry<String>>[
                      const PopupMenuItem<String>(
                        value: 'edit',
                        child: Text('Edit'),
                      ),
                      PopupMenuItem<String>(
                        value: note.isArchived ? 'unarchive' : 'archive',
                        child: Text(note.isArchived ? 'Unarchive' : 'Archive'),
                      ),
                      const PopupMenuItem<String>(
                        value: 'trash',
                        child: Text('Move to Trash'),
                      ),
                    ],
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
                _notePreviewText(note.body),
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
            if (note.tags.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: note.tags.map((String tag) => Chip(
                  label: Text(tag),
                  visualDensity: VisualDensity.compact,
                  backgroundColor: AppColors.softLavender,
                  labelStyle: const TextStyle(
                    color: AppColors.primaryPurple,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                )).toList(growable: false),
              ),
            ],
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
