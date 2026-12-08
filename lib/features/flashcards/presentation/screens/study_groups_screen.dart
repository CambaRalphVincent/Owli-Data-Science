import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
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
        _error = 'Could not load study groups. Check your connection and try again.';
        _loading = false;
      });
    }
  }

  Future<String?> _askForText({
    required String title,
    required String label,
    int maxLength = 60,
    String initialText = '',
  }) async {
    final TextEditingController controller = TextEditingController(text: initialText);
    final String? result = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          maxLength: maxLength,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: label),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('Continue'),
          ),
        ],
      ),
    );
    controller.dispose();
    return result;
  }

  Future<void> _createGroup() async {
    final String? name = await _askForText(
      title: 'Create a study group',
      label: 'Group name',
    );
    if (!mounted || name == null || name.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final String code = await widget.repository.createGroup(name);
      if (!mounted) return;
      await Clipboard.setData(ClipboardData(text: code));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Group created. Invite code $code copied.')),
      );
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
      maxLength: 8,
    );
    if (!mounted || code == null || code.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      await widget.repository.joinGroup(code);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You joined the study group.')),
      );
      await _reload();
    } catch (_) {
      if (mounted) _showError('Could not join with that code. Check it and try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Study groups')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: <Widget>[
                const Text(
                  'Plan and track study work together.',
                  style: TextStyle(color: AppColors.mutedPlum, fontSize: 15),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  children: <Widget>[
                    FilledButton.icon(
                      onPressed: _busy ? null : _createGroup,
                      icon: const Icon(Icons.group_add_outlined),
                      label: const Text('Create group'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _busy ? null : _joinGroup,
                      icon: const Icon(Icons.meeting_room_outlined),
                      label: const Text('Join with code'),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (_loading)
                  const Center(child: CircularProgressIndicator())
                else if (_error != null)
                  Center(
                    child: Column(
                      children: <Widget>[
                        Text(_error!, textAlign: TextAlign.center),
                        TextButton(onPressed: _reload, child: const Text('Retry')),
                      ],
                    ),
                  )
                else if (_groups.isEmpty)
                  const Card(
                    color: AppColors.cardSurface,
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'No groups yet. Create one or enter an invite code to join.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                else
                  ..._groups.map((StudyGroup group) => Card(
                    color: AppColors.cardSurface,
                    child: ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.softLavender,
                        child: Icon(Icons.groups_rounded, color: AppColors.primaryPurple),
                      ),
                      title: Text(group.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('${group.memberIds.length} members · ${group.role}'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => StudyGroupBoardScreen(
                            group: group,
                            repository: widget.repository,
                          ),
                        ),
                      ),
                    ),
                  )),
              ],
            ),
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
      builder: (BuildContext dialogContext) => StatefulBuilder(
        builder: (BuildContext context, StateSetter setDialogState) => AlertDialog(
          title: const Text('Add a task'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(controller: title, maxLength: 120, decoration: const InputDecoration(labelText: 'Task')),
              TextField(controller: details, maxLength: 1000, maxLines: 3, decoration: const InputDecoration(labelText: 'Details')),
              const SizedBox(height: 8),
              DropdownButtonFormField<String?>(
                initialValue: assignee,
                decoration: const InputDecoration(labelText: 'Assign to (optional)'),
                items: <DropdownMenuItem<String?>>[
                  const DropdownMenuItem<String?>(value: null, child: Text('Unassigned')),
                  ...members.map((StudyGroupMember member) => DropdownMenuItem<String?>(
                    value: member.userId,
                    child: Text('${member.userId} · ${member.role}', overflow: TextOverflow.ellipsis),
                  )),
                ],
                onChanged: (String? value) => setDialogState(() => assignee = value),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Add task')),
          ],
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not add this task.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.group.name),
        actions: <Widget>[
          IconButton(
            tooltip: 'Copy invite code',
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: widget.group.id));
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Invite code copied.')),
                );
              }
            },
            icon: const Icon(Icons.content_copy_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1100),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: <Widget>[
                if (widget.group.canEditTasks)
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: () async {
                        final List<StudyGroupMember> members = await _membersFuture;
                        if (mounted) await _addTask(members);
                      },
                      icon: const Icon(Icons.add_task_rounded),
                      label: const Text('Add task'),
                    ),
                  ),
                const SizedBox(height: 12),
                StreamBuilder<List<StudyGroupTask>>(
                  stream: widget.repository.watchTasks(widget.group.id),
                  builder: (BuildContext context, AsyncSnapshot<List<StudyGroupTask>> snapshot) {
                    if (snapshot.hasError) {
                      return const Card(child: Padding(
                        padding: EdgeInsets.all(20),
                        child: Text('Could not load group tasks. Check that the latest Firestore rules are deployed.'),
                      ));
                    }
                    if (!snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final List<StudyGroupTask> tasks = snapshot.data!;
                    return Column(
                      children: StudyTaskStatus.values.map((StudyTaskStatus status) {
                        final List<StudyGroupTask> matching = tasks
                            .where((StudyGroupTask task) => task.status == status)
                            .toList(growable: false);
                        return Card(
                          color: AppColors.cardSurface,
                          child: ExpansionTile(
                            initiallyExpanded: status == StudyTaskStatus.todo,
                            title: Text('${status.label} · ${matching.length}'),
                            children: matching.isEmpty
                                ? const <Widget>[
                                    Padding(
                                      padding: EdgeInsets.all(14),
                                      child: Text('No tasks in this column yet.'),
                                    ),
                                  ]
                                : matching.map((StudyGroupTask task) => ListTile(
                                    title: Text(task.title),
                                    subtitle: Text(
                                      task.details.isEmpty ? 'Created by ${task.createdBy}' : task.details,
                                    ),
                                    trailing: widget.group.canEditTasks
                                        ? PopupMenuButton<StudyTaskStatus>(
                                            tooltip: 'Move task',
                                            onSelected: (StudyTaskStatus next) async {
                                              try {
                                                await widget.repository.updateTask(
                                                  groupId: widget.group.id,
                                                  taskId: task.id,
                                                  status: next,
                                                );
                                              } catch (_) {
                                                if (mounted) {
                                                  ScaffoldMessenger.of(context).showSnackBar(
                                                    const SnackBar(content: Text('Could not update task status.')),
                                                  );
                                                }
                                              }
                                            },
                                            itemBuilder: (BuildContext context) => StudyTaskStatus.values
                                                .map((StudyTaskStatus next) => PopupMenuItem<StudyTaskStatus>(
                                                      value: next,
                                                      child: Text('Move to ${next.label}'),
                                                    ))
                                                .toList(),
                                            child: const Icon(Icons.more_vert_rounded),
                                          )
                                        : Text(status.label),
                                  )).toList(),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
                const SizedBox(height: 18),
                Card(
                  color: AppColors.cardSurface,
                  child: ExpansionTile(
                    title: Text('Members · ${widget.group.memberIds.length}'),
                    children: <Widget>[
                      FutureBuilder<List<StudyGroupMember>>(
                        future: _membersFuture,
                        builder: (BuildContext context, AsyncSnapshot<List<StudyGroupMember>> snapshot) {
                          if (!snapshot.hasData) {
                            return const Padding(
                              padding: EdgeInsets.all(16),
                              child: CircularProgressIndicator(),
                            );
                          }
                          return Column(
                            children: snapshot.data!.map((StudyGroupMember member) {
                              final bool isOwner = member.role == 'owner';
                              return ListTile(
                                title: Text(member.userId, overflow: TextOverflow.ellipsis),
                                trailing: widget.group.isOwner && !isOwner
                                    ? DropdownButton<String>(
                                        value: member.role,
                                        items: const <DropdownMenuItem<String>>[
                                          DropdownMenuItem<String>(value: 'editor', child: Text('Editor')),
                                          DropdownMenuItem<String>(value: 'viewer', child: Text('Viewer')),
                                        ],
                                        onChanged: (String? role) async {
                                          if (role == null) return;
                                          try {
                                            await widget.repository.updateMemberRole(
                                              groupId: widget.group.id,
                                              memberId: member.userId,
                                              role: role,
                                            );
                                            setState(() {
                                              _membersFuture = widget.repository.fetchMembers(widget.group.id);
                                            });
                                          } catch (_) {
                                            if (mounted) {
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                const SnackBar(content: Text('Only the group owner can change member roles.')),
                                              );
                                            }
                                          }
                                        },
                                      )
                                    : Text(isOwner ? 'Owner' : member.role),
                              );
                            }).toList(),
                          );
                        },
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
