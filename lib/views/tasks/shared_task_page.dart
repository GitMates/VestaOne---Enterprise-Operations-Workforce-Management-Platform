import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../backend/supabase_client.dart';
import '../../backend/task_service.dart';
import '../../models/task_model.dart';
import '../../theme/app_theme.dart';
import '../../utils/task_sync_helper.dart';
import 'reopen_notes.dart';

class SharedTaskPage extends StatefulWidget {
  final String departmentSlug;
  final String recipientName;
  final List<String> taskIds;

  const SharedTaskPage({
    super.key,
    required this.departmentSlug,
    required this.recipientName,
    required this.taskIds,
  });

  @override
  State<SharedTaskPage> createState() => _SharedTaskPageState();
}

class _SharedTaskPageState extends State<SharedTaskPage> {
  static const _amber700 = Color(0xFFB45309);
  final _taskService = TaskService();

  List<TaskModel> _tasks = [];
  bool _loading = true;
  String? _error;
  bool _updating = false;
  RealtimeChannel? _tasksChannel;
  TaskSyncBus? _syncBus;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _loadTasks();
    _syncBus = TaskSyncBus((taskId) {
      if (widget.taskIds.contains(taskId) && mounted) {
        _loadTasks(silent: true);
      }
    });
    _pollTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _loadTasks(silent: true),
    );
    _tasksChannel = supabase
        .channel('shared-tasks-sync')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'tasks',
          callback: (payload) {
            final id = payload.newRecord['id'] as String?;
            if (id != null && widget.taskIds.contains(id) && mounted) {
              _loadTasks(silent: true);
            }
          },
        )
        .subscribe();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _syncBus?.dispose();
    if (_tasksChannel != null) {
      supabase.removeChannel(_tasksChannel!);
    }
    super.dispose();
  }

  String _formatSlug(String slug) {
    return slug
        .split('-')
        .where((s) => s.isNotEmpty)
        .map((w) => w[0].toUpperCase() + w.substring(1))
        .join(' ');
  }

  Future<void> _loadTasks({bool silent = false}) async {
    if (widget.taskIds.isEmpty) {
      setState(() {
        _loading = false;
        _error = 'No tasks were specified in this share link.';
      });
      return;
    }

    if (!silent) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      List<TaskModel> loaded = [];

      // Try SECURITY DEFINER RPC first (works for both logged-in and external recipients)
      try {
        final rpcData = await supabase.rpc(
          'get_shared_tasks',
          params: {'p_ids': widget.taskIds},
        );
        if (rpcData is List) {
          loaded = rpcData
              .map((e) => TaskModel.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList();
        }
      } catch (_) {
        // Fallback to direct table query when authenticated
        final data = await supabase
            .from('tasks')
            .select(
              '*, assignee:profiles!tasks_assigned_to_fkey(full_name, department_id), creator:profiles!tasks_assigned_by_fkey(full_name)',
            )
            .inFilter('id', widget.taskIds)
            .order('created_at', ascending: false);

        loaded = (data as List)
            .map((e) => TaskModel.fromJson(e as Map<String, dynamic>))
            .toList();
      }

      if (mounted) {
        setState(() {
          _tasks = loaded;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Unable to load shared task details. Please make sure you are signed in or the shared-task access policy is enabled.';
        });
      }
    }
  }

  Future<void> _toggleChecklistItem(int taskIdx, int itemIdx) async {
    if (_updating) return;
    final task = _tasks[taskIdx];
    final updated = List<String>.from(task.checklist);
    final item = updated[itemIdx];
    if (item.startsWith('[x] ')) {
      updated[itemIdx] = '[ ] ${item.substring(4)}';
    } else if (item.startsWith('[ ] ')) {
      updated[itemIdx] = '[x] ${item.substring(4)}';
    } else {
      updated[itemIdx] = '[x] $item';
    }

    setState(() {
      _tasks[taskIdx] = task.copyWith(checklist: updated);
      _updating = true;
    });

    try {
      try {
        await supabase.rpc(
          'update_shared_task_checklist',
          params: {
            'p_task_id': task.id,
            'p_checklist': jsonEncode(updated),
          },
        );
      } catch (_) {
        await _taskService.updateChecklist(task.id, updated);
      }
      _syncBus?.notify(task.id);
    } catch (e) {
      if (mounted) {
        setState(() => _tasks[taskIdx] = task);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update checklist: $e'),
            backgroundColor: AppColors.red600,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  Future<void> _updateStatus(int taskIdx, String newStatus) async {
    if (_updating) return;
    final task = _tasks[taskIdx];
    setState(() => _updating = true);

    try {
      try {
        await supabase.rpc(
          'update_shared_task_status',
          params: {
            'p_task_id': task.id,
            'p_status': newStatus,
          },
        );
      } on PostgrestException catch (e) {
        // P0001: refused by a task rule, e.g. an open query. Don't retry.
        if (e.code == 'P0001') rethrow;
        await _taskService.updateTaskStatus(task.id, newStatus);
      }
      _syncBus?.notify(task.id);

      if (mounted) {
        setState(() {
          _tasks[taskIdx] = task.copyWith(status: newStatus);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              newStatus == 'completed'
                  ? 'Task marked as completed!'
                  : 'Task status updated to ${_statusLabel(newStatus)}',
            ),
            backgroundColor: newStatus == 'completed' ? AppColors.emerald700 : AppColors.blue700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to update status: ${e is PostgrestException ? e.message : e}'),
            backgroundColor: AppColors.red600,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'pending':
        return 'Pending';
      case 'in_progress':
        return 'In Progress';
      case 'completed':
        return 'Completed';
      default:
        return status;
    }
  }

  Color _statusColor(TaskModel task) {
    if (task.isOverdue) return AppColors.red600;
    switch (task.status) {
      case 'completed':
        return AppColors.emerald700;
      case 'in_progress':
        return AppColors.blue700;
      case 'pending':
        return _amber700;
      default:
        return AppColors.slate600;
    }
  }

  String _fmtDate(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) {
    final deptLabel = _tasks.isNotEmpty
        ? _tasks.first.department
        : _formatSlug(widget.departmentSlug);
    final recipientLabel = _formatSlug(widget.recipientName);

    return Scaffold(
      backgroundColor: AppColors.slate50,
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: AppColors.slate200)),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.blue700,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.assignment_turned_in_outlined, size: 18, color: Colors.white),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text(
                                'VestaOne',
                                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.slate900),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.blue50,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: AppColors.blue100),
                                ),
                                child: Text(
                                  deptLabel,
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.blue700),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Shared with $recipientLabel',
                            style: const TextStyle(fontSize: 12, color: AppColors.slate500),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: _loading ? null : _loadTasks,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      tooltip: 'Refresh',
                      color: AppColors.slate600,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 460),
                          child: Container(
                            margin: const EdgeInsets.all(24),
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.slate200),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.lock_outline_rounded, size: 36, color: AppColors.slate400),
                                const SizedBox(height: 12),
                                Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(fontSize: 13, color: AppColors.slate600, height: 1.5),
                                ),
                                const SizedBox(height: 16),
                                ElevatedButton.icon(
                                  onPressed: _loadTasks,
                                  icon: const Icon(Icons.refresh_rounded, size: 16),
                                  label: const Text('Try Again'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                    : _tasks.isEmpty
                        ? const Center(
                            child: Text(
                              'No tasks found for this link.',
                              style: TextStyle(fontSize: 14, color: AppColors.slate500),
                            ),
                          )
                        : SingleChildScrollView(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
                            child: Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 720),
                                child: Column(
                                  children: _tasks
                                      .asMap()
                                      .entries
                                      .map((entry) => _buildTaskCard(entry.key, entry.value))
                                      .toList(),
                                ),
                              ),
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _buildTaskCard(int taskIdx, TaskModel task) {
    final sColor = _statusColor(task);
    final total = task.checklist.length;
    final done = task.checklist.where((c) => c.startsWith('[x] ')).length;
    final allDone = done == total;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.slate200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(8),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: const BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.slate200)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.slate100,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    task.taskCode,
                    style: const TextStyle(
                      fontSize: 12,
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w700,
                      color: AppColors.slate800,
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: sColor.withAlpha(20),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    task.isOverdue ? 'Overdue' : _statusLabel(task.status),
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: sColor),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.slate900),
                ),
                if (task.description != null && task.description!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    task.description!,
                    style: const TextStyle(fontSize: 13, color: AppColors.slate600, height: 1.5),
                  ),
                ],
                ReopenNotesBanner(task: task),
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.slate50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.slate200),
                  ),
                  child: Wrap(
                    spacing: 24,
                    runSpacing: 14,
                    children: [
                      _detailItem('Status', task.isOverdue ? 'Overdue' : _statusLabel(task.status), sColor),
                      _detailItem('Priority', task.priorityLabel, task.priority == 'critical' ? AppColors.red600 : AppColors.slate900),
                      _detailItem('Department', task.department, AppColors.slate900),
                      _detailItem('Created By', task.assignedByName ?? 'Unknown', AppColors.slate900),
                      _detailItem('Due Date', _fmtDate(task.dueDate), task.isOverdue ? AppColors.red600 : AppColors.slate900),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                const Text('Status Actions', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.slate900)),
                const SizedBox(height: 10),
                if (task.status == 'completed')
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.emerald50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.emerald200),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.check_circle_rounded, size: 16, color: AppColors.emerald700),
                        SizedBox(width: 8),
                        Text(
                          'This task is completed',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.emerald700),
                        ),
                      ],
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (task.status == 'pending')
                        _actionButton(
                          'Start Progress',
                          Icons.play_arrow,
                          AppColors.blue700,
                          _updating ? null : () => _updateStatus(taskIdx, 'in_progress'),
                        ),
                      if (task.status == 'in_progress')
                        _actionButton(
                          'Mark Complete',
                          Icons.check_circle,
                          AppColors.emerald700,
                          (!_updating && task.isChecklistComplete)
                              ? () => _updateStatus(taskIdx, 'completed')
                              : null,
                        ),
                    ],
                  ),
                if (task.status == 'in_progress' && !task.isChecklistComplete) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.lock_outline, size: 13, color: _amber700),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Complete all checklist items ($done/$total) to unlock Mark Complete',
                            style: const TextStyle(fontSize: 11, color: _amber700, fontWeight: FontWeight.w500),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (task.checklist.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.slate50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.slate200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.checklist_rounded, size: 16, color: AppColors.slate700),
                            const SizedBox(width: 6),
                            const Text('Checklist', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.slate900)),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: allDone ? AppColors.emerald50 : AppColors.slate200,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '$done/$total',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  fontFamily: 'monospace',
                                  color: allDone ? AppColors.emerald700 : AppColors.slate700,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: total == 0 ? 0 : done / total,
                            minHeight: 4,
                            backgroundColor: AppColors.slate200,
                            valueColor: AlwaysStoppedAnimation<Color>(allDone ? AppColors.emerald700 : AppColors.blue600),
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...task.checklist.asMap().entries.map((entry) {
                          final i = entry.key;
                          final item = entry.value;
                          final checked = item.startsWith('[x] ');
                          final label = checked ? item.substring(4) : item.startsWith('[ ] ') ? item.substring(4) : item;
                          return Padding(
                            padding: EdgeInsets.only(bottom: i == total - 1 ? 0 : 6),
                            child: InkWell(
                              onTap: task.status == 'completed' ? null : () => _toggleChecklistItem(taskIdx, i),
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                decoration: BoxDecoration(
                                  color: checked ? AppColors.emerald50 : Colors.white,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: checked ? AppColors.emerald200 : AppColors.slate200),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      checked ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                                      size: 18,
                                      color: checked ? AppColors.emerald700 : AppColors.slate400,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        label,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: checked ? FontWeight.w400 : FontWeight.w500,
                                          color: checked ? AppColors.slate500 : AppColors.slate900,
                                          decoration: checked ? TextDecoration.lineThrough : null,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailItem(String label, String value, Color valueColor) {
    return SizedBox(
      width: 140,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppColors.slate500)),
          const SizedBox(height: 2),
          Text(value, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: valueColor)),
        ],
      ),
    );
  }

  Widget _actionButton(String label, IconData icon, Color color, VoidCallback? onPressed) {
    final effectiveColor = onPressed != null ? color : AppColors.slate400;
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 14, color: effectiveColor),
      label: Text(label),
      style: OutlinedButton.styleFrom(
        foregroundColor: effectiveColor,
        disabledForegroundColor: AppColors.slate400,
        side: BorderSide(color: effectiveColor.withAlpha(80)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
      ),
    );
  }
}
