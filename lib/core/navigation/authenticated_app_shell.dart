import 'package:material_ui/material_ui.dart';

import '../../features/flashcards/data/repositories/firebase_study_repository.dart';

import 'app_shell.dart';

class AuthenticatedAppShell extends StatefulWidget {
  const AuthenticatedAppShell({super.key});

  @override
  State<AuthenticatedAppShell> createState() =>
      _AuthenticatedAppShellState();
}

class _AuthenticatedAppShellState
    extends State<AuthenticatedAppShell> {
  late final FirebaseStudyRepository _studyRepository;

  @override
  void initState() {
    super.initState();

    _studyRepository = FirebaseStudyRepository();
  }

  @override
  Widget build(BuildContext context) {
    return AppShell(
      studyRepository: _studyRepository,
      studySubjectId: 'general',
    );
  }
}