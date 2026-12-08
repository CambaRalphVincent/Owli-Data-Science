import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/services/ai_study_service.dart';
import '../../../notes/domain/models/note_item.dart';

class AiStudyScreen extends StatelessWidget {
  const AiStudyScreen({
    super.key,
    required this.note,
    required this.service,
  });

  final NoteItem note;
  final AiStudyService service;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(note.title.isEmpty ? 'AI Study Tools' : note.title),
          bottom: const TabBar(
            isScrollable: true,
            tabs: <Widget>[
              Tab(icon: Icon(Icons.summarize_outlined), text: 'Summary'),
              Tab(icon: Icon(Icons.quiz_outlined), text: 'Quiz'),
              Tab(icon: Icon(Icons.psychology_alt_outlined), text: 'Reviewer'),
            ],
          ),
        ),
        body: TabBarView(
          children: <Widget>[
            _SummaryTab(note: note, service: service),
            _QuizTab(note: note, service: service),
            _ReviewerTab(note: note, service: service),
          ],
        ),
      ),
    );
  }
}

class _SummaryTab extends StatefulWidget {
  const _SummaryTab({required this.note, required this.service});

  final NoteItem note;
  final AiStudyService service;

  @override
  State<_SummaryTab> createState() => _SummaryTabState();
}

class _SummaryTabState extends State<_SummaryTab> {
  AiStudySummary? _summary;
  bool _loading = false;
  String? _error;

  Future<void> _summarize() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final AiStudySummary result = await widget.service.summarize(
        noteTitle: widget.note.title,
        noteBody: widget.note.body,
      );
      if (mounted) setState(() => _summary = result);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not summarize this note. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => _ToolPage(
    children: <Widget>[
      const _IntroCard(
        icon: Icons.summarize_outlined,
        title: 'Study summary',
        description: 'Turn your note into a concise review of its key ideas.',
      ),
      FilledButton.icon(
        key: const ValueKey('ai_study_summarize'),
        onPressed: _loading ? null : _summarize,
        icon: _loading
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.auto_awesome_rounded),
        label: Text(_loading ? 'Summarizing…' : 'Create summary'),
      ),
      if (_error != null) _InlineMessage(text: _error!, isError: true),
      if (_summary case final AiStudySummary summary) ...<Widget>[
        if (summary.usedLocalFallback)
          const _FallbackNotice(),
        _ResultCard(
          title: 'Key ideas',
          child: SelectableText(summary.text),
        ),
      ],
      const _PrivacyNote(),
    ],
  );
}

class _QuizTab extends StatefulWidget {
  const _QuizTab({required this.note, required this.service});

  final NoteItem note;
  final AiStudyService service;

  @override
  State<_QuizTab> createState() => _QuizTabState();
}

class _QuizTabState extends State<_QuizTab> {
  List<AiQuizQuestion> _questions = const <AiQuizQuestion>[];
  int _index = 0;
  int _score = 0;
  int? _selection;
  bool _loading = false;
  bool _checked = false;
  String? _error;

  AiQuizQuestion? get _current =>
      _questions.isEmpty ? null : _questions[_index];

  Future<void> _startQuiz() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
      _questions = const <AiQuizQuestion>[];
      _index = 0;
      _score = 0;
      _selection = null;
      _checked = false;
    });
    try {
      final List<AiQuizQuestion> questions = await widget.service.generateQuiz(
        noteTitle: widget.note.title,
        noteBody: widget.note.body,
        questionCount: 5,
      );
      if (mounted) setState(() => _questions = questions);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not create a quiz from this note. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _checkAnswer() {
    final AiQuizQuestion? question = _current;
    if (question == null || _selection == null || _checked) return;
    setState(() {
      _checked = true;
      if (_selection == question.correctAnswerIndex) _score++;
    });
  }

  void _nextQuestion() {
    if (_index + 1 >= _questions.length) {
      setState(() => _questions = const <AiQuizQuestion>[]);
      return;
    }
    setState(() {
      _index++;
      _selection = null;
      _checked = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final AiQuizQuestion? question = _current;
    return _ToolPage(
      children: <Widget>[
        const _IntroCard(
          icon: Icons.quiz_outlined,
          title: 'Quick quiz',
          description: 'Check what you remember with questions based on this note.',
        ),
        if (_questions.isEmpty)
          FilledButton.icon(
            key: const ValueKey('ai_study_start_quiz'),
            onPressed: _loading ? null : _startQuiz,
            icon: _loading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.play_arrow_rounded),
            label: Text(_loading ? 'Preparing questions…' : 'Start quiz'),
          ),
        if (_error != null) _InlineMessage(text: _error!, isError: true),
        if (question != null) ...<Widget>[
          if (question.usedLocalFallback) const _FallbackNotice(),
          Text(
            'Question ${_index + 1} of ${_questions.length} · Score $_score',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: AppColors.primaryPurple,
              fontWeight: FontWeight.w700,
            ),
          ),
          _ResultCard(
            title: question.topic,
            child: Text(
              question.question,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          for (int i = 0; i < question.options.length; i++)
            _QuizOption(
              label: question.options[i],
              selected: _selection == i,
              enabled: !_checked,
              correct: _checked && i == question.correctAnswerIndex,
              incorrect: _checked &&
                  _selection == i &&
                  i != question.correctAnswerIndex,
              onTap: () => setState(() => _selection = i),
            ),
          if (_checked)
            _InlineMessage(
              text: '${_selection == question.correctAnswerIndex ? 'Correct. ' : 'Review this one. '}${question.explanation}',
              isError: _selection != question.correctAnswerIndex,
            ),
          FilledButton(
            onPressed: _checked
                ? _nextQuestion
                : _selection == null
                    ? null
                    : _checkAnswer,
            child: Text(
              _checked
                  ? (_index + 1 == _questions.length ? 'Finish quiz' : 'Next question')
                  : 'Check answer',
            ),
          ),
          const _PrivacyNote(),
        ],
      ],
    );
  }
}

class _ReviewerTab extends StatefulWidget {
  const _ReviewerTab({required this.note, required this.service});

  final NoteItem note;
  final AiStudyService service;

  @override
  State<_ReviewerTab> createState() => _ReviewerTabState();
}

class _ReviewerTabState extends State<_ReviewerTab> {
  final TextEditingController _answerController = TextEditingController();
  AiQuizQuestion? _prompt;
  AiReviewFeedback? _feedback;
  bool _loading = false;
  String? _error;
  final Set<String> _weakAreas = <String>{};

  Future<void> _nextPrompt() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
      _feedback = null;
      _answerController.clear();
    });
    try {
      final List<AiQuizQuestion> questions = await widget.service.generateQuiz(
        noteTitle: widget.note.title,
        noteBody: widget.note.body,
        questionCount: 1,
      );
      if (mounted) setState(() => _prompt = questions.first);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not prepare a reviewer prompt. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _evaluate() async {
    final AiQuizQuestion? prompt = _prompt;
    final String answer = _answerController.text.trim();
    if (prompt == null || answer.isEmpty || _loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final AiReviewFeedback result = await widget.service.evaluateAnswer(
        noteTitle: widget.note.title,
        noteBody: widget.note.body,
        question: prompt.question,
        expectedAnswer: prompt.correctAnswer,
        userAnswer: answer,
      );
      if (!mounted) return;
      setState(() {
        _feedback = result;
        if (!result.isCorrect && result.weakArea.isNotEmpty) {
          _weakAreas.add(result.weakArea);
        }
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not review this answer. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _answerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ToolPage(
    children: <Widget>[
      const _IntroCard(
        icon: Icons.psychology_alt_outlined,
        title: 'Active recall reviewer',
        description: 'Answer in your own words. Owli will check the key ideas and help you spot what to revisit.',
      ),
      FilledButton.icon(
        key: const ValueKey('ai_study_reviewer_start'),
        onPressed: _loading ? null : _nextPrompt,
        icon: _loading
            ? const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(_prompt == null ? Icons.play_arrow_rounded : Icons.skip_next_rounded),
        label: Text(_loading
            ? 'Preparing…'
            : _prompt == null
                ? 'Start reviewer'
                : 'Next question'),
      ),
      if (_error != null) _InlineMessage(text: _error!, isError: true),
      if (_prompt case final AiQuizQuestion prompt) ...<Widget>[
        if (prompt.usedLocalFallback) const _FallbackNotice(),
        _ResultCard(
          title: prompt.topic,
          child: Text(
            'Explain in your own words: ${prompt.question}',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        TextField(
          key: const ValueKey('ai_study_reviewer_answer'),
          controller: _answerController,
          minLines: 3,
          maxLines: 6,
          enabled: _feedback == null && !_loading,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            labelText: 'Your answer',
            hintText: 'Write what you remember…',
            alignLabelWithHint: true,
          ),
        ),
        FilledButton.icon(
          onPressed: (_feedback == null &&
                  _answerController.text.trim().isNotEmpty &&
                  !_loading)
              ? _evaluate
              : null,
          icon: _loading
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.check_circle_outline),
          label: Text(_loading ? 'Reviewing…' : 'Review my answer'),
        ),
        if (_feedback case final AiReviewFeedback feedback) ...<Widget>[
          if (feedback.usedLocalFallback) const _FallbackNotice(),
          _InlineMessage(
            text: feedback.feedback,
            isError: !feedback.isCorrect,
          ),
          if (_weakAreas.isNotEmpty)
            _ResultCard(
              title: 'Topics to revisit',
              child: Text(_weakAreas.join('\n')),
            ),
        ],
        const _PrivacyNote(),
      ],
    ],
  );
}

class _ToolPage extends StatelessWidget {
  const _ToolPage({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
        children: <Widget>[
          for (int i = 0; i < children.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: 14),
            children[i],
          ],
        ],
      ),
    ),
  );
}

class _IntroCard extends StatelessWidget {
  const _IntroCard({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(icon, color: AppColors.primaryPurple, size: 26),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 5),
                Text(description, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(title, style: Theme.of(context).textTheme.labelLarge?.copyWith(
            color: AppColors.primaryPurple,
            fontWeight: FontWeight.w800,
          )),
          const SizedBox(height: 8),
          child,
        ],
      ),
    ),
  );
}

class _QuizOption extends StatelessWidget {
  const _QuizOption({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.correct,
    required this.incorrect,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final bool correct;
  final bool incorrect;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color background = correct
        ? AppColors.positiveMint.withValues(alpha: 0.12)
        : incorrect
            ? AppColors.destructiveRed.withValues(alpha: 0.08)
            : selected
                ? AppColors.primaryPurple.withValues(alpha: 0.08)
                : Theme.of(context).colorScheme.surface;
    final Color border = correct
        ? AppColors.positiveMint
        : incorrect
            ? AppColors.destructiveRed
            : selected
                ? AppColors.primaryPurple
                : Theme.of(context).colorScheme.outlineVariant;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: border),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  correct
                      ? Icons.check_circle
                      : incorrect
                          ? Icons.cancel
                          : selected
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                  color: border,
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(label)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FallbackNotice extends StatelessWidget {
  const _FallbackNotice();

  @override
  Widget build(BuildContext context) => const _InlineMessage(
    text: 'AI is unavailable, so this result uses a basic offline fallback.',
    isError: false,
  );
}

class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote();

  @override
  Widget build(BuildContext context) => Text(
    'The selected note text is sent to Firebase AI Logic when online. Review AI output before relying on it.',
    style: Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}

class _InlineMessage extends StatelessWidget {
  const _InlineMessage({required this.text, required this.isError});

  final String text;
  final bool isError;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: (isError ? AppColors.destructiveRed : AppColors.primaryPurple)
          .withValues(alpha: 0.09),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: (isError ? AppColors.destructiveRed : AppColors.primaryPurple)
            .withValues(alpha: 0.28),
      ),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: isError
            ? AppColors.destructiveRed
            : Theme.of(context).colorScheme.onSurface,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
