import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/cosmic_widgets.dart';
import '../../data/repositories/study_group_repository.dart';

class StudyGroupsScreen extends StatefulWidget {
  const StudyGroupsScreen({super.key, required this.repository});

  final StudyGroupRepository repository;

  @override
  State<StudyGroupsScreen> createState() => _StudyGroupsScreenState();
}

class _StudyGroupsScreenState extends State<StudyGroupsScreen> {
  List<StudyGroup> _groups = const <StudyGroup>[];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<StudyGroup> groups = await widget.repository.fetchMyGroups();
      if (!mounted) return;
      setState(() {
        _groups = groups;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error =
            'Could not load study groups. Check your connection and try again.';
        _loading = false;
      });
    }
  }

  Future<String?> _askForText({
    required String title,
    required String label,
    required IconData icon,
    int maxLength = 60,
    String initialText = '',
  }) async {
    final TextEditingController controller = TextEditingController(
      text: initialText,
    );
    final String? result = await showDialog<String>(
      context: context,
      barrierColor: const Color(0xFF140933).withValues(alpha: 0.72),
      builder: (BuildContext dialogContext) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: CosmicModalEntrance(
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.cardSurface,
              borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
              border: Border.all(
                color: AppColors.lavenderBorder,
                width: 1.4,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: AppColors.cosmicGradientBottom.withValues(alpha: 0.34),
                  blurRadius: 32,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: const BoxDecoration(
                      color: AppColors.softLavender,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(icon, color: AppColors.cosmicViolet, size: 26),
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: AppTypography.sectionTitle().copyWith(fontSize: 20),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: controller,
                  maxLength: maxLength,
                  textCapitalization: TextCapitalization.sentences,
                  style: AppTypography.body(),
                  decoration: InputDecoration(labelText: label),
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.softLavender,
                          foregroundColor: AppColors.deepPlum,
                          minimumSize: const Size(0, 48),
                          shape: const StadiumBorder(),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () =>
                            Navigator.pop(dialogContext, controller.text.trim()),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.cosmicViolet,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 48),
                          shape: const StadiumBorder(),
                        ),
                        child: const Text('Continue'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _createGroup() async {
    final String? name = await _askForText(
      title: 'Create a study group',
      label: 'Group name',
      icon: Icons.group_add_rounded,
    );
    if (!mounted || name == null || name.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final String code = await widget.repository.createGroup(name);
      if (!mounted) return;
      await Clipboard.setData(ClipboardData(text: code));
      if (!mounted) return;
      showCosmicSnackBar(context, 'Group created. Invite code $code copied.');
      await _reload();
    } catch (_) {
      if (mounted) _showError('Could not create the group. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _joinGroup() async {
    final String? code = await _askForText(
      title: 'Join a study group',
      label: '8-character invite code',
      icon: Icons.meeting_room_rounded,
      maxLength: 8,
    );
    if (!mounted || code == null || code.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      await widget.repository.joinGroup(code);
      if (!mounted) return;
      showCosmicSnackBar(context, 'You joined the study group.');
      await _reload();
    } catch (_) {
      if (mounted) {
        _showError('Could not join with that code. Check it and try again.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showError(String message) {
    showCosmicSnackBar(context, message, isError: true);
  }

  @override
  Widget build(BuildContext context) {
    return CosmicBackground(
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
                      onPressed: () => Navigator.of(context).maybePop(),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.cardSurface,
                        foregroundColor: AppColors.deepPlum,
                        fixedSize: const Size(44, 44),
                        padding: EdgeInsets.zero,
                      ),
                      icon: const Icon(Icons.chevron_left_rounded, size: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Study groups',
                            style: AppTypography.screenTitle(),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Plan and track study work together.',
                            style: AppTypography.screenSubtitle(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                      children: <Widget>[
                        CosmicEntrance(
                          index: 0,
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            children: <Widget>[
                              FilledButton.icon(
                                onPressed: _busy ? null : _createGroup,
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.cardSurface,
                                  foregroundColor: AppColors.cosmicViolet,
                                ),
                                icon: const Icon(Icons.group_add_outlined),
                                label: const Text('Create group'),
                              ),
                              OutlinedButton.icon(
                                onPressed: _busy ? null : _joinGroup,
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: Colors.white.withValues(
                                    alpha: 0.14,
                                  ),
                                  foregroundColor: Colors.white,
                                  side: BorderSide(
                                    color: Colors.white.withValues(alpha: 0.36),
                                  ),
                                ),
                                icon: const Icon(Icons.meeting_room_outlined),
                                label: const Text('Join with code'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        if (_loading)
                          const Padding(
                            padding: EdgeInsets.all(32),
                            child: Center(
                              child: CircularProgressIndicator(
                                color: Colors.white,
                              ),
                            ),
                          )
                        else if (_error != null)
                          CosmicCard(
                            showBackPlate: false,
                            child: Column(
                              children: <Widget>[
                                const Icon(
                                  Icons.cloud_off_rounded,
                                  color: AppColors.destructiveRed,
                                  size: 32,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: AppTypography.body(),
                                ),
                                const SizedBox(height: 12),
                                TextButton(
                                  onPressed: _reload,
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          )
                        else if (_groups.isEmpty)
                          CosmicEntrance(
                            index: 1,
                            child: CosmicCard(
                              showBackPlate: true,
                              padding: const EdgeInsets.all(26),
                              child: Column(
                                children: <Widget>[
                                  Container(
                                    width: 56,
                                    height: 56,
                                    decoration: const BoxDecoration(
                                      color: AppColors.softLavender,
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      Icons.groups_rounded,
                                      color: AppColors.cosmicViolet,
                                      size: 28,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'No groups yet. Create one or enter an invite code to join.',
                                    textAlign: TextAlign.center,
                                    style: AppTypography.bodyMuted(),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          for (int i = 0; i < _groups.length; i++) ...<Widget>[
                            if (i > 0) const SizedBox(height: 12),
                            CosmicEntrance(
                              index: i + 1,
                              child: CosmicCard(
                                showBackPlate: false,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                onTap: () => Navigator.of(context).push<void>(
                                  MaterialPageRoute<void>(
                                    builder: (_) => StudyGroupBoardScreen(
                                      group: _groups[i],
                                      repository: widget.repository,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Container(
                                      width: 46,
                                      height: 46,
                                      decoration: const BoxDecoration(
                                        color: AppColors.softLavender,
                                        shape: BoxShape.circle,
                                      ),
                                      alignment: Alignment.center,
                                      child: const Icon(
                                        Icons.groups_rounded,
                                        color: AppColors.cosmicViolet,
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            _groups[i].name,
                                            style: AppTypography.cardTitle(),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${_groups[i].memberIds.length} members · ${_groups[i].role}',
                                            style: AppTypography.bodyMuted(),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      color: AppColors.cosmicViolet,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                      ],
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

class StudyGroupBoardScreen extends StatefulWidget {
  const StudyGroupBoardScreen({
    super.key,
    required this.group,
    required this.repository,
  });

  final StudyGroup group;
  final StudyGroupRepository repository;

  @override
  State<StudyGroupBoardScreen> createState() => _StudyGroupBoardScreenState();
}

class _StudyGroupBoardScreenState extends State<StudyGroupBoardScreen> {
  late Future<List<StudyGroupMember>> _membersFuture;

  @override
  void initState() {
    super.initState();
    _membersFuture = widget.repository.fetchMembers(widget.group.id);
  }

  Future<void> _addTask(List<StudyGroupMember> members) async {
    final TextEditingController title = TextEditingController();
    final TextEditingController details = TextEditingController();
    String? assignee;
    final bool? submitted = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0xFF140933).withValues(alpha: 0.72),
      builder: (BuildContext dialogContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) => Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: CosmicModalEntrance(
            child: SingleChildScrollView(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.cardSurface,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
                  border: Border.all(
                    color: AppColors.lavenderBorder,
                    width: 1.4,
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
                padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Center(
                      child: Container(
                        width: 52,
                        height: 52,
                        decoration: const BoxDecoration(
                          color: AppColors.softLavender,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.add_task_rounded,
                          color: AppColors.cosmicViolet,
                          size: 26,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Add a task',
                      textAlign: TextAlign.center,
                      style: AppTypography.sectionTitle().copyWith(
                        fontSize: 20,
                      ),
                    ),
                    const SizedBox(height: 18),
                    TextField(
                      controller: title,
                      maxLength: 120,
                      style: AppTypography.body(),
                      decoration: const InputDecoration(labelText: 'Task'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: details,
                      maxLength: 1000,
                      maxLines: 3,
                      style: AppTypography.body(),
                      decoration: const InputDecoration(labelText: 'Details'),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String?>(
                      initialValue: assignee,
                      decoration: const InputDecoration(
                        labelText: 'Assign to (optional)',
                      ),
                      items: <DropdownMenuItem<String?>>[
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Unassigned'),
                        ),
                        ...members.map(
                          (StudyGroupMember member) =>
                              DropdownMenuItem<String?>(
                                value: member.userId,
                                child: Text(
                                  '${member.userId} · ${member.role}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                        ),
                      ],
                      onChanged: (String? value) =>
                          setDialogState(() => assignee = value),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: FilledButton(
                            onPressed: () =>
                                Navigator.pop(dialogContext, false),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.softLavender,
                              foregroundColor: AppColors.deepPlum,
                              minimumSize: const Size(0, 48),
                              shape: const StadiumBorder(),
                            ),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => Navigator.pop(dialogContext, true),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.cosmicViolet,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 48),
                              shape: const StadiumBorder(),
                            ),
                            child: const Text('Add task'),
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
    );
    final String taskTitle = title.text.trim();
    final String taskDetails = details.text.trim();
    title.dispose();
    details.dispose();
    if (submitted != true || taskTitle.isEmpty || !mounted) return;
    try {
      await widget.repository.createTask(
        groupId: widget.group.id,
        title: taskTitle,
        details: taskDetails,
        assignedTo: assignee,
      );
    } catch (_) {
      if (mounted) {
        showCosmicSnackBar(context, 'Could not add this task.', isError: true);
      }
    }
  }

  Color _statusAccent(StudyTaskStatus status) => switch (status) {
    StudyTaskStatus.todo => AppColors.cosmicViolet,
    StudyTaskStatus.inProgress => AppColors.warmGold,
    StudyTaskStatus.done => AppColors.positiveMint,
  };

  @override
  Widget build(BuildContext context) {
    return CosmicBackground(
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
                      onPressed: () => Navigator.of(context).maybePop(),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.cardSurface,
                        foregroundColor: AppColors.deepPlum,
                        fixedSize: const Size(44, 44),
                        padding: EdgeInsets.zero,
                      ),
                      icon: const Icon(Icons.chevron_left_rounded, size: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            widget.group.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.screenTitle(),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${widget.group.memberIds.length} members · Task board',
                            style: AppTypography.screenSubtitle(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Copy invite code',
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: widget.group.id),
                        );
                        if (!mounted) return;
                        showCosmicSnackBar(this.context, 'Invite code copied.');
                      },
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.cardSurface,
                        foregroundColor: AppColors.cosmicViolet,
                        fixedSize: const Size(44, 44),
                        padding: EdgeInsets.zero,
                      ),
                      icon: const Icon(Icons.content_copy_rounded, size: 20),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                      children: <Widget>[
                        if (widget.group.canEditTasks)
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.icon(
                              onPressed: () async {
                                final List<StudyGroupMember> members =
                                    await _membersFuture;
                                if (mounted) await _addTask(members);
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.cardSurface,
                                foregroundColor: AppColors.cosmicViolet,
                              ),
                              icon: const Icon(Icons.add_task_rounded),
                              label: const Text('Add task'),
                            ),
                          ),
                        const SizedBox(height: 14),
                        StreamBuilder<List<StudyGroupTask>>(
                          stream: widget.repository.watchTasks(widget.group.id),
                          builder:
                              (
                                BuildContext context,
                                AsyncSnapshot<List<StudyGroupTask>> snapshot,
                              ) {
                                if (snapshot.hasError) {
                                  return CosmicCard(
                                    showBackPlate: false,
                                    child: Text(
                                      'Could not load group tasks. Check that the latest Firestore rules are deployed.',
                                      style: AppTypography.body(),
                                    ),
                                  );
                                }
                                if (!snapshot.hasData) {
                                  return const Padding(
                                    padding: EdgeInsets.all(28),
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                      ),
                                    ),
                                  );
                                }
                                final List<StudyGroupTask> tasks =
                                    snapshot.data!;
                                return Column(
                                  children: StudyTaskStatus.values.map((
                                    StudyTaskStatus status,
                                  ) {
                                    final List<StudyGroupTask> matching = tasks
                                        .where(
                                          (StudyGroupTask task) =>
                                              task.status == status,
                                        )
                                        .toList(growable: false);
                                    final Color accent = _statusAccent(status);
                                    return Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 12,
                                      ),
                                      child: CosmicCard(
                                        showBackPlate: false,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        child: Theme(
                                          data: Theme.of(context).copyWith(
                                            dividerColor: Colors.transparent,
                                          ),
                                          child: ExpansionTile(
                                            initiallyExpanded:
                                                status == StudyTaskStatus.todo,
                                            leading: Container(
                                              width: 12,
                                              height: 12,
                                              decoration: BoxDecoration(
                                                color: accent,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            title: Text(
                                              '${status.label} · ${matching.length}',
                                              style: AppTypography.cardTitle(),
                                            ),
                                            children: matching.isEmpty
                                                ? <Widget>[
                                                    Padding(
                                                      padding:
                                                          const EdgeInsets.fromLTRB(
                                                            16,
                                                            4,
                                                            16,
                                                            16,
                                                          ),
                                                      child: Text(
                                                        'No tasks in this column yet.',
                                                        style: AppTypography
                                                            .bodyMuted(),
                                                      ),
                                                    ),
                                                  ]
                                                : matching.map((
                                                    StudyGroupTask task,
                                                  ) {
                                                    return ListTile(
                                                      title: Text(
                                                        task.title,
                                                        style: AppTypography
                                                                .body()
                                                            .copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                            ),
                                                      ),
                                                      subtitle: Text(
                                                        task.details.isEmpty
                                                            ? 'Created by ${task.createdBy}'
                                                            : task.details,
                                                        style: AppTypography
                                                            .bodyMuted(),
                                                      ),
                                                      trailing:
                                                          widget
                                                              .group
                                                              .canEditTasks
                                                          ? PopupMenuButton<
                                                              StudyTaskStatus
                                                            >(
                                                              tooltip:
                                                                  'Move task',
                                                              onSelected:
                                                                  (
                                                                    StudyTaskStatus
                                                                    next,
                                                                  ) async {
                                                                    try {
                                                                      await widget
                                                                          .repository
                                                                          .updateTask(
                                                                            groupId:
                                                                                widget.group.id,
                                                                            taskId:
                                                                                task.id,
                                                                            status:
                                                                                next,
                                                                          );
                                                                    } catch (_) {
                                                                      if (mounted) {
                                                                        showCosmicSnackBar(
                                                                          this.context,
                                                                          'Could not update task status.',
                                                                          isError:
                                                                              true,
                                                                        );
                                                                      }
                                                                    }
                                                                  },
                                                              itemBuilder:
                                                                  (
                                                                    BuildContext
                                                                    context,
                                                                  ) => StudyTaskStatus
                                                                      .values
                                                                      .map(
                                                                        (
                                                                          StudyTaskStatus
                                                                          next,
                                                                        ) => PopupMenuItem<StudyTaskStatus>(
                                                                          value:
                                                                              next,
                                                                          child: Text(
                                                                            'Move to ${next.label}',
                                                                          ),
                                                                        ),
                                                                      )
                                                                      .toList(),
                                                              child: const Icon(
                                                                Icons
                                                                    .more_vert_rounded,
                                                                color: AppColors
                                                                    .cosmicViolet,
                                                              ),
                                                            )
                                                          : Text(
                                                              status.label,
                                                              style:
                                                                  AppTypography
                                                                      .label(),
                                                            ),
                                                    );
                                                  }).toList(),
                                          ),
                                        ),
                                      ),
                                    );
                                  }).toList(),
                                );
                              },
                        ),
                        const SizedBox(height: 6),
                        CosmicCard(
                          showBackPlate: false,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          child: Theme(
                            data: Theme.of(
                              context,
                            ).copyWith(dividerColor: Colors.transparent),
                            child: ExpansionTile(
                              leading: const Icon(
                                Icons.people_alt_rounded,
                                color: AppColors.cosmicViolet,
                              ),
                              title: Text(
                                'Members · ${widget.group.memberIds.length}',
                                style: AppTypography.cardTitle(),
                              ),
                              children: <Widget>[
                                FutureBuilder<List<StudyGroupMember>>(
                                  future: _membersFuture,
                                  builder:
                                      (
                                        BuildContext context,
                                        AsyncSnapshot<List<StudyGroupMember>>
                                        snapshot,
                                      ) {
                                        if (!snapshot.hasData) {
                                          return const Padding(
                                            padding: EdgeInsets.all(16),
                                            child: CircularProgressIndicator(),
                                          );
                                        }
                                        return Column(
                                          children: snapshot.data!.map((
                                            StudyGroupMember member,
                                          ) {
                                            final bool isOwner =
                                                member.role == 'owner';
                                            return ListTile(
                                              title: Text(
                                                member.userId,
                                                overflow: TextOverflow.ellipsis,
                                                style: AppTypography.body(),
                                              ),
                                              trailing:
                                                  widget.group.isOwner &&
                                                      !isOwner
                                                  ? DropdownButton<String>(
                                                      value: member.role,
                                                      items: const <DropdownMenuItem<String>>[
                                                        DropdownMenuItem<
                                                          String
                                                        >(
                                                          value: 'editor',
                                                          child: Text('Editor'),
                                                        ),
                                                        DropdownMenuItem<
                                                          String
                                                        >(
                                                          value: 'viewer',
                                                          child: Text('Viewer'),
                                                        ),
                                                      ],
                                                      onChanged:
                                                          (String? role) async {
                                                            if (role == null) {
                                                              return;
                                                            }
                                                            try {
                                                              await widget
                                                                  .repository
                                                                  .updateMemberRole(
                                                                    groupId:
                                                                        widget
                                                                            .group
                                                                            .id,
                                                                    memberId:
                                                                        member
                                                                            .userId,
                                                                    role: role,
                                                                  );
                                                              if (!mounted) {
                                                                return;
                                                              }
                                                              setState(() {
                                                                _membersFuture =
                                                                    widget
                                                                        .repository
                                                                        .fetchMembers(
                                                                          widget
                                                                              .group
                                                                              .id,
                                                                        );
                                                              });
                                                            } catch (_) {
                                                              if (mounted) {
                                                                showCosmicSnackBar(
                                                                  this.context,
                                                                  'Only the group owner can change member roles.',
                                                                  isError: true,
                                                                );
                                                              }
                                                            }
                                                          },
                                                    )
                                                  : Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 10,
                                                            vertical: 4,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: isOwner
                                                            ? AppColors
                                                                  .warmCream
                                                            : AppColors
                                                                  .softLavender,
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              999,
                                                            ),
                                                      ),
                                                      child: Text(
                                                        isOwner
                                                            ? 'Owner'
                                                            : member.role,
                                                        style: AppTypography
                                                            .caption(
                                                              color: isOwner
                                                                  ? AppColors
                                                                        .warmCreamForeground
                                                                  : AppColors
                                                                        .cosmicViolet,
                                                            )
                                                            .copyWith(
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                            ),
                                                      ),
                                                    ),
                                            );
                                          }).toList(),
                                        );
                                      },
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
            ],
          ),
        ),
      ),
    );
  }
}
