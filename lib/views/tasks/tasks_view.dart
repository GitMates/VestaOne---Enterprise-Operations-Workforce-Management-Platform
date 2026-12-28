import 'package:flutter/material.dart';

import '../../backend/department_service.dart';
import '../../backend/employee_service.dart';
import '../../backend/query_service.dart';
import '../../backend/task_read_service.dart';
import '../../backend/task_service.dart';
import '../../models/department_model.dart';
import '../../models/employee_model.dart';
import '../../models/query_model.dart';
import '../../models/task_model.dart';
import '../../theme/app_theme.dart';

class TasksView extends StatefulWidget {
  final EmployeeModel currentUser;

  const TasksView({super.key, required this.currentUser});

  @override
  State<TasksView> createState() => _TasksViewState();
}

class _TasksViewState extends State<TasksView> with SingleTickerProviderStateMixin {
  String _scope = 'all';
  String _search = '';
  String _deptFilter = 'all';
  String _statusFilter = 'all';
  String _priorityFilter = 'all';
  bool _overdueOnly = false;
  int? _selectedIndex;

  final _taskService = TaskService();
  final _deptService = DepartmentService();
  final _employeeService = EmployeeService();
  final _queryService = QueryService();
  final _taskReadService = TaskReadService();

  List<TaskModel> _tasks = [];
  List<DepartmentModel> _departments = [];
  List<EmployeeModel> _employees = [];
  Map<String, List<QueryModel>> _taskQueries = {};
  Set<String> _queryTaskIds = {};
  bool _loading = true;

  late AnimationController _blinkCtrl;

  bool get _isMD => widget.currentUser.isMD;

  @override
  void initState() {
    super.initState();
    _blinkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _loadData();
  }

  @override
  void dispose() {
    _blinkCtrl.dispose();
    super.dispose();
  }

  Future<void> _markTaskRead(TaskModel task) async {
    if (task.isRead) return;
    if (task.assignedTo != widget.currentUser.id) return;
    try {
      await _taskReadService.markTaskRead(task.id);
    } catch (_) {}
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _isMD || widget.currentUser.isGM
            ? _taskService.getAllTasks()
            : _taskService.getTasksForUser(widget.currentUser.id),
        _deptService.getActiveDepartments(),
        _employeeService.getAllEmployees(),
        _queryService.getQueriesAssignedToUser(widget.currentUser.id),
      ]);
      final assignedQueries = (results[3] as List<QueryModel>).where((q) => q.isOpen).toList();
      final tasks = results[0] as List<TaskModel>;
      setState(() {
        _tasks = tasks;
        _departments = results[1] as List<DepartmentModel>;
        _employees = (results[2] as List<EmployeeModel>).where((e) => e.isActive).toList();
        _queryTaskIds = assignedQueries.map((q) => q.taskId).toSet();
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Map<String, String> get _deptFilterItems {
    final map = <String, String>{'all': 'All Departments'};
    map['Managing Director'] = 'Managing Director';
    map['General Manager'] = 'General Manager';
    for (final d in _departments) {
      map[d.name] = d.name;
    }
    return map;
  }

  List<TaskModel> get _filtered {
    return _tasks.where((t) {
      if (widget.currentUser.isGM && t.visibility == 'md_private') return false;
      if (_overdueOnly && !t.isOverdue) return false;
      if (_deptFilter != 'all' && t.department != _deptFilter) return false;
      if (_statusFilter != 'all') {
        if (_statusFilter == 'overdue' && !t.isOverdue) return false;
        if (_statusFilter != 'overdue' && t.status != _statusFilter) return false;
      }
      if (_priorityFilter != 'all' && t.priority != _priorityFilter) return false;
      if (_scope == 'my' && t.assignedTo != widget.currentUser.id && !_queryTaskIds.contains(t.id)) return false;
      if (_scope == 'md-private' && t.visibility != 'md_private') return false;
      if (_search.isNotEmpty) {
        final q = _search.toLowerCase();
        return t.title.toLowerCase().contains(q) ||
            t.taskCode.toLowerCase().contains(q) ||
            (t.assignedToName?.toLowerCase().contains(q) ?? false);
      }
      return true;
    }).toList();
  }

  Future<void> _loadQueriesForTask(String taskId) async {
    if (_taskQueries.containsKey(taskId)) return;
    try {
      final queries = await _queryService.getQueriesForTask(taskId);
      setState(() => _taskQueries[taskId] = queries);
    } catch (_) {}
  }

  Future<void> _showRaiseQueryDialog(TaskModel task) async {
    final reasonCtl = TextEditingController();
    String? selectedDept;
    String? selectedUserId;
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          child: Container(
            width: 480,
            padding: const EdgeInsets.all(24),
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF3C7),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.help_outline, size: 18, color: Color(0xFFB45309)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Raise Query', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.slate900)),
                            Text('On: ${task.taskCode} — ${task.title}', style: const TextStyle(fontSize: 11, color: AppColors.slate500), maxLines: 1, overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text('Assign Query To (Department)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700)),
                  const SizedBox(height: 6),
                  PopupMenuButton<String>(
                    onSelected: (v) => setDialogState(() => selectedDept = v),
                    offset: const Offset(0, 42),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    elevation: 4,
                    itemBuilder: (_) {
                      final items = <PopupMenuEntry<String>>[];
                      for (final name in ['Managing Director', 'General Manager']) {
                        final sel = name == selectedDept;
                        items.add(PopupMenuItem<String>(
                          value: name,
                          height: 40,
                          child: Row(
                            children: [
                              if (sel) const Icon(Icons.check, size: 14, color: AppColors.blue700) else const SizedBox(width: 14),
                              const SizedBox(width: 8),
                              Text(name, style: TextStyle(fontSize: 13, fontWeight: sel ? FontWeight.w600 : FontWeight.w400, color: sel ? AppColors.blue700 : AppColors.slate700)),
                            ],
                          ),
                        ));
                      }
                      items.add(const PopupMenuDivider(height: 8));
                      for (final d in _departments) {
                        final sel = d.name == selectedDept;
                        items.add(PopupMenuItem<String>(
                          value: d.name,
                          height: 40,
                          child: Row(
                            children: [
                              if (sel) const Icon(Icons.check, size: 14, color: AppColors.blue700) else const SizedBox(width: 14),
                              const SizedBox(width: 8),
                              Expanded(child: Text(d.name, style: TextStyle(fontSize: 13, fontWeight: sel ? FontWeight.w600 : FontWeight.w400, color: sel ? AppColors.blue700 : AppColors.slate700))),
                            ],
                          ),
                        ));
                      }
                      return items;
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.slate300),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.business_outlined, size: 15, color: AppColors.slate500),
                          const SizedBox(width: 8),
                          Expanded(child: Text(selectedDept ?? 'Select department / role', style: TextStyle(fontSize: 13, color: selectedDept != null ? AppColors.slate900 : AppColors.slate400))),
                          const Icon(Icons.unfold_more, size: 16, color: AppColors.slate400),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('Assign Query To (Person — optional)', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700)),
                  const SizedBox(height: 6),
                  PopupMenuButton<String>(
                    onSelected: (v) => setDialogState(() => selectedUserId = v == '__none__' ? null : v),
                    offset: const Offset(0, 42),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    elevation: 4,
                    itemBuilder: (_) {
                      final items = <PopupMenuEntry<String>>[];
                      items.add(PopupMenuItem<String>(
                        value: '__none__',
                        height: 40,
                        child: Row(
                          children: [
                            if (selectedUserId == null) const Icon(Icons.check, size: 14, color: AppColors.blue700) else const SizedBox(width: 14),
                            const SizedBox(width: 8),
                            Text('No specific person', style: TextStyle(fontSize: 13, fontWeight: selectedUserId == null ? FontWeight.w600 : FontWeight.w400, color: selectedUserId == null ? AppColors.blue700 : AppColors.slate700)),
                          ],
                        ),
                      ));
                      items.add(const PopupMenuDivider(height: 8));
                      for (final e in _employees) {
                        if (e.id == widget.currentUser.id) continue;
                        final sel = e.id == selectedUserId;
                        items.add(PopupMenuItem<String>(
                          value: e.id,
                          height: 40,
                          child: Row(
                            children: [
                              if (sel) const Icon(Icons.check, size: 14, color: AppColors.blue700) else const SizedBox(width: 14),
                              const SizedBox(width: 8),
                              Expanded(child: Text('${e.fullName} (${e.roleName})', style: TextStyle(fontSize: 13, fontWeight: sel ? FontWeight.w600 : FontWeight.w400, color: sel ? AppColors.blue700 : AppColors.slate700))),
                            ],
                          ),
                        ));
                      }
                      return items;
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.slate300),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.person_outline, size: 15, color: AppColors.slate500),
                          const SizedBox(width: 8),
                          Expanded(child: Text(
                            selectedUserId != null
                                ? _employees.where((e) => e.id == selectedUserId).firstOrNull?.fullName ?? 'Unknown'
                                : 'No specific person',
                            style: const TextStyle(fontSize: 13, color: AppColors.slate900),
                          )),
                          const Icon(Icons.unfold_more, size: 16, color: AppColors.slate400),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text('Reason *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700)),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: reasonCtl,
                    maxLines: 3,
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Please describe the reason' : null,
                    style: const TextStyle(fontSize: 13),
                    decoration: const InputDecoration(
                      hintText: 'e.g. Need confirmation on billing terms from CRM team before proceeding...',
                      contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      SizedBox(
                        height: 36,
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 16), textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        height: 36,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            if (!formKey.currentState!.validate()) return;
                            if (selectedDept == null) {
                              ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Please select a department or role'), backgroundColor: AppColors.red600, behavior: SnackBarBehavior.floating));
                              return;
                            }
                            try {
                              await _queryService.createQuery(
                                taskId: task.id,
                                raisedBy: widget.currentUser.id,
                                assignedToUser: selectedUserId,
                                assignedToDepartment: selectedDept,
                                reason: reasonCtl.text.trim(),
                              );
                              if (ctx.mounted) Navigator.of(ctx).pop(true);
                            } catch (e) {
                              if (ctx.mounted) {
                                ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.red600, behavior: SnackBarBehavior.floating));
                              }
                            }
                          },
                          icon: const Icon(Icons.send_outlined, size: 14),
                          label: const Text('Raise Query'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFB45309),
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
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
    );

    if (result == true) {
      _taskQueries.remove(task.id);
      _loadQueriesForTask(task.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Query raised successfully'), backgroundColor: AppColors.emerald700, behavior: SnackBarBehavior.floating));
      }
    }
  }

  Future<void> _updateStatus(TaskModel task, String newStatus) async {
    try {
      await _taskService.updateTaskStatus(task.id, newStatus);
      _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.red600, behavior: SnackBarBehavior.floating));
      }
    }
  }

  Future<void> _toggleChecklistItem(TaskModel task, int index) async {
    final updated = List<String>.from(task.checklist);
    final item = updated[index];
    if (item.startsWith('[x] ')) {
      updated[index] = '[ ] ${item.substring(4)}';
    } else if (item.startsWith('[ ] ')) {
      updated[index] = '[x] ${item.substring(4)}';
    } else {
      updated[index] = '[x] $item';
    }
    try {
      await _taskService.updateChecklist(task.id, updated);
      _loadData();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.red600, behavior: SnackBarBehavior.floating));
      }
    }
  }

  static const _amber700 = Color(0xFFB45309);
  static const _amber50 = Color(0xFFFFFBEB);
  static const _red700 = Color(0xFFB91C1C);

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 1100;
    final filtered = _filtered;
    final selected = _selectedIndex != null && _selectedIndex! < filtered.length ? filtered[_selectedIndex!] : null;

    if (selected != null) _loadQueriesForTask(selected.id);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1440),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header(),
            const SizedBox(height: 20),
            _scopeTabs(),
            const SizedBox(height: 16),
            _filterRow(),
            const SizedBox(height: 16),
            if (_loading)
              const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator(strokeWidth: 2)))
            else if (isWide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 7, child: _taskList(filtered)),
                  if (selected != null) ...[
                    const SizedBox(width: 24),
                    Expanded(flex: 5, child: _taskDetail(selected)),
                  ],
                ],
              )
            else ...[
              if (selected != null) ...[
                _taskDetail(selected),
                const SizedBox(height: 16),
              ],
              _taskList(filtered),
            ],
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Task Management', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.slate900, letterSpacing: -0.3)),
              SizedBox(height: 4),
              Text('Create, assign, track, and review tasks across departments', style: TextStyle(fontSize: 13, color: AppColors.slate600)),
            ],
          ),
        ),
        const SizedBox(width: 16),
        IconButton(
          onPressed: _loadData,
          icon: const Icon(Icons.refresh, size: 18, color: AppColors.slate500),
          tooltip: 'Refresh',
        ),
      ],
    );
  }

  Widget _scopeTabs() {
    final scopes = [
      ('all', 'All Tasks'),
      ('my', 'My Tasks'),
      if (_isMD) ('md-private', 'MD Private'),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.slate100, borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.slate200)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: scopes.map((s) {
          final active = _scope == s.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 2),
            child: InkWell(
              onTap: () => setState(() => _scope = s.$1),
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: active ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: active ? [BoxShadow(color: Colors.black.withAlpha(13), blurRadius: 2, offset: const Offset(0, 1))] : null,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (s.$1 == 'md-private')
                      const Padding(padding: EdgeInsets.only(right: 4), child: Icon(Icons.lock, size: 12, color: AppColors.slate700)),
                    Text(s.$2, style: TextStyle(fontSize: 12, fontWeight: active ? FontWeight.w600 : FontWeight.w500, color: active ? AppColors.slate900 : AppColors.slate600)),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _filterRow() {
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SizedBox(
          width: 220,
          height: 36,
          child: TextField(
            onChanged: (v) => setState(() => _search = v),
            style: const TextStyle(fontSize: 13),
            decoration: InputDecoration(
              hintText: 'Search tasks...',
              prefixIcon: const Icon(Icons.search, size: 18),
              contentPadding: const EdgeInsets.symmetric(vertical: 0),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: AppColors.slate300)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: AppColors.slate300)),
            ),
          ),
        ),
        _popupFilter(value: _deptFilter, items: _deptFilterItems, onChanged: (v) => setState(() => _deptFilter = v)),
        _popupFilter(
          value: _statusFilter,
          items: const {'all': 'All Statuses', 'pending': 'Pending', 'in_progress': 'In Progress', 'completed': 'Completed', 'overdue': 'Overdue'},
          onChanged: (v) => setState(() => _statusFilter = v),
        ),
        _popupFilter(
          value: _priorityFilter,
          items: const {'all': 'All Priorities', 'critical': 'Critical', 'high': 'High', 'medium': 'Medium', 'low': 'Low'},
          onChanged: (v) => setState(() => _priorityFilter = v),
        ),
        InkWell(
          onTap: () => setState(() => _overdueOnly = !_overdueOnly),
          borderRadius: BorderRadius.circular(6),
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: _overdueOnly ? AppColors.red50 : Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: _overdueOnly ? AppColors.red600 : AppColors.slate300),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(_overdueOnly ? Icons.check_box : Icons.check_box_outline_blank, size: 16, color: _overdueOnly ? AppColors.red600 : AppColors.slate400),
                const SizedBox(width: 6),
                Text('Overdue Only', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _overdueOnly ? _red700 : AppColors.slate700)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _popupFilter({required String value, required Map<String, String> items, required ValueChanged<String> onChanged}) {
    return PopupMenuButton<String>(
      onSelected: onChanged,
      offset: const Offset(0, 38),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      elevation: 4,
      itemBuilder: (_) => items.entries.map((e) {
        final sel = e.key == value;
        return PopupMenuItem<String>(
          value: e.key,
          height: 38,
          child: Row(
            children: [
              if (sel) const Icon(Icons.check, size: 14, color: AppColors.blue700) else const SizedBox(width: 14),
              const SizedBox(width: 8),
              Text(e.value, style: TextStyle(fontSize: 12, fontWeight: sel ? FontWeight.w600 : FontWeight.w400, color: sel ? AppColors.blue700 : AppColors.slate700)),
            ],
          ),
        );
      }).toList(),
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6), border: Border.all(color: AppColors.slate300)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(items[value] ?? value, style: const TextStyle(fontSize: 12, color: AppColors.slate700)),
            const SizedBox(width: 4),
            const Icon(Icons.keyboard_arrow_down, size: 16, color: AppColors.slate400),
          ],
        ),
      ),
    );
  }

  Widget _taskList(List<TaskModel> tasks) {
    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.slate200)),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.slate200))),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('${tasks.length} tasks', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.slate700)),
                Text('${tasks.where((t) => t.isOverdue).length} overdue',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: tasks.any((t) => t.isOverdue) ? AppColors.red600 : AppColors.slate500)),
              ],
            ),
          ),
          if (tasks.isEmpty)
            const Padding(padding: EdgeInsets.all(40), child: Text('No tasks match your filters.', style: TextStyle(fontSize: 14, color: AppColors.slate500)))
          else
            ...tasks.asMap().entries.map((entry) {
              final i = entry.key;
              final t = entry.value;
              return _taskCard(t, i, _selectedIndex == i);
            }),
        ],
      ),
    );
  }

  Widget _taskCard(TaskModel task, int index, bool isSelected) {
    final statusInfo = _statusStyle(task);
    final isUnread = !task.isRead;

    if (isUnread && !isSelected) {
      return AnimatedBuilder(
        animation: _blinkCtrl,
        builder: (context, child) {
          final t = _blinkCtrl.value;
          return InkWell(
            onTap: () {
              _markTaskRead(task);
              setState(() => _selectedIndex = index);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              decoration: BoxDecoration(
                color: Color.lerp(const Color(0xFFFEE2E2), const Color(0xFFFECACA), t),
                border: Border(
                  left: BorderSide(color: Color.lerp(AppColors.red600, AppColors.red800, t)!, width: 3),
                  bottom: const BorderSide(color: Color(0xFFFCA5A5)),
                ),
              ),
              child: child,
            ),
          );
        },
        child: _taskCardContent(task, statusInfo, isUnread: true),
      );
    }

    return InkWell(
      onTap: () {
        if (isUnread) _markTaskRead(task);
        setState(() => _selectedIndex = index);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.blue50 : Colors.white,
          border: const Border(bottom: BorderSide(color: AppColors.slate100)),
        ),
        child: _taskCardContent(task, statusInfo),
      ),
    );
  }

  Widget _taskCardContent(TaskModel task, _StatusStyle statusInfo, {bool isUnread = false}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(task.taskCode, style: const TextStyle(fontSize: 12, fontFamily: 'monospace', fontWeight: FontWeight.w600, color: AppColors.slate700)),
                  const Text('·', style: TextStyle(fontSize: 12, color: AppColors.slate400)),
                  Text(task.department, style: const TextStyle(fontSize: 12, color: AppColors.slate500)),
                  const Text('·', style: TextStyle(fontSize: 12, color: AppColors.slate400)),
                  Text('Due ${_fmtDate(task.dueDate)}', style: const TextStyle(fontSize: 12, color: AppColors.slate500)),
                  if (task.visibility == 'md_private') ...[
                    const Text('·', style: TextStyle(fontSize: 12, color: AppColors.slate400)),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(color: AppColors.slate100, borderRadius: BorderRadius.circular(3)),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.lock, size: 10, color: AppColors.slate700),
                          SizedBox(width: 3),
                          Text('MD-private', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.slate700)),
                        ],
                      ),
                    ),
                  ],
                  if (isUnread)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(color: AppColors.red600, borderRadius: BorderRadius.circular(3)),
                      child: const Text('NEW', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Colors.white, letterSpacing: 0.5)),
                    ),
                ],
              ),
              const SizedBox(height: 5),
              Text(task.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.slate900)),
              const SizedBox(height: 3),
              Text('Assigned to ${task.assignedToName ?? 'Unknown'} · ${task.priorityLabel}', style: const TextStyle(fontSize: 12, color: AppColors.slate600)),
              if (_queryTaskIds.contains(task.id)) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: const Color(0xFFFDE68A)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.help_outline, size: 12, color: Color(0xFFB45309)),
                      const SizedBox(width: 4),
                      Text(
                        'Query pending on you',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFFB45309)),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(color: statusInfo.bg, borderRadius: BorderRadius.circular(4)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(statusInfo.icon, size: 12, color: statusInfo.color),
              const SizedBox(width: 4),
              Text(task.isOverdue ? 'Overdue' : _statusLabel(task.status), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: statusInfo.color)),
            ],
          ),
        ),
      ],
    );
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'pending': return 'Pending';
      case 'in_progress': return 'In Progress';
      case 'completed': return 'Completed';
      default: return status;
    }
  }

  _StatusStyle _statusStyle(TaskModel task) {
    if (task.isOverdue) return _StatusStyle(AppColors.red600, AppColors.red50, Icons.warning_amber);
    switch (task.status) {
      case 'completed': return _StatusStyle(AppColors.emerald700, AppColors.emerald50, Icons.check_circle_outline);
      case 'in_progress': return _StatusStyle(AppColors.blue700, AppColors.blue50, Icons.access_time);
      case 'pending': return _StatusStyle(_amber700, _amber50, Icons.radio_button_unchecked);
      default: return _StatusStyle(AppColors.slate600, AppColors.slate100, Icons.access_time);
    }
  }

  Widget _taskDetail(TaskModel task) {
    final statusInfo = _statusStyle(task);
    final queries = _taskQueries[task.id] ?? [];
    final openQueries = queries.where((q) => q.isOpen).toList();

    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.slate200)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.slate200))),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(task.taskCode, style: const TextStyle(fontSize: 14, fontFamily: 'monospace', fontWeight: FontWeight.w700, color: AppColors.slate900)),
                IconButton(icon: const Icon(Icons.close, size: 18), onPressed: () => setState(() => _selectedIndex = null), padding: EdgeInsets.zero, constraints: const BoxConstraints(), color: AppColors.slate500),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(task.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.slate900)),
                if (task.description != null && task.description!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(task.description!, style: const TextStyle(fontSize: 13, color: AppColors.slate600, height: 1.5)),
                ],
                const SizedBox(height: 20),
                _detailGrid(task, statusInfo),
                const SizedBox(height: 20),
                const Text('Status Actions', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.slate900)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (task.status == 'pending')
                      _actionButton('Start Progress', Icons.play_arrow, AppColors.blue700, () => _updateStatus(task, 'in_progress')),
                    if (task.status == 'in_progress')
                      _actionButton(
                        'Mark Complete',
                        Icons.check_circle,
                        AppColors.emerald700,
                        task.isChecklistComplete ? () => _updateStatus(task, 'completed') : null,
                      ),
                    if (task.status == 'completed')
                      _actionButton('Reopen', Icons.replay, _amber700, () => _updateStatus(task, 'in_progress')),
                    if (task.status != 'completed')
                      _actionButton('Raise Query', Icons.help_outline, _amber700, () => _showRaiseQueryDialog(task)),
                  ],
                ),
                if (task.checklist.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const Text('Checklist', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.slate900)),
                      const SizedBox(width: 8),
                      Text(
                        '${task.checklist.where((c) => c.startsWith('[x] ')).length}/${task.checklist.length}',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.slate500),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ...task.checklist.asMap().entries.map((entry) {
                    final i = entry.key;
                    final item = entry.value;
                    final checked = item.startsWith('[x] ');
                    final label = checked ? item.substring(4) : item.startsWith('[ ] ') ? item.substring(4) : item;
                    return InkWell(
                      onTap: () => _toggleChecklistItem(task, i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Icon(
                              checked ? Icons.check_box : Icons.check_box_outline_blank,
                              size: 18,
                              color: checked ? AppColors.emerald700 : AppColors.slate400,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: checked ? AppColors.slate400 : AppColors.slate900,
                                  decoration: checked ? TextDecoration.lineThrough : null,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
                if (queries.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const Text('Queries', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.slate900)),
                      const SizedBox(width: 8),
                      if (openQueries.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                          decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(10)),
                          child: Text('${openQueries.length} open', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: _amber700)),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...queries.map((q) => _queryCard(q)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _queryCard(QueryModel query) {
    final isOpen = query.isOpen;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isOpen ? const Color(0xFFFFFBEB) : AppColors.slate50,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: isOpen ? const Color(0xFFFDE68A) : AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(isOpen ? Icons.help_outline : Icons.check_circle_outline, size: 14, color: isOpen ? _amber700 : AppColors.emerald700),
              const SizedBox(width: 6),
              Text(query.queryCode, style: const TextStyle(fontSize: 11, fontFamily: 'monospace', fontWeight: FontWeight.w600, color: AppColors.slate700)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: isOpen ? const Color(0xFFFDE68A) : AppColors.emerald50,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(query.status.toUpperCase(), style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: isOpen ? _amber700 : AppColors.emerald700)),
              ),
              const Spacer(),
              if (isOpen && (query.assignedToUser == widget.currentUser.id || _isMD))
                SizedBox(
                  height: 24,
                  child: TextButton(
                    onPressed: () async {
                      await _queryService.resolveQuery(query.id);
                      _taskQueries.remove(query.taskId);
                      _loadQueriesForTask(query.taskId);
                    },
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8), textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600)),
                    child: const Text('Resolve'),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (query.assignedToDepartment != null)
            Text('Depends on: ${query.assignedToDepartment}${query.assignedToName != null ? ' (${query.assignedToName})' : ''}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.blue800)),
          const SizedBox(height: 2),
          Text(query.reason, style: TextStyle(fontSize: 12, color: isOpen ? const Color(0xFF92400E) : AppColors.slate600, fontStyle: FontStyle.italic)),
          const SizedBox(height: 4),
          Text('Raised by ${query.raisedByName ?? 'Unknown'}', style: const TextStyle(fontSize: 10, color: AppColors.slate500)),
          if (query.isResolved) ...[
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.emerald50,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: AppColors.emerald200),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.check_circle, size: 10, color: AppColors.emerald700),
                  const SizedBox(width: 4),
                  Text(
                    'Resolved by ${query.assignedToName ?? 'Unknown'}',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.emerald700),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _detailGrid(TaskModel task, _StatusStyle statusInfo) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.slate50, borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.slate200)),
      child: Wrap(
        spacing: 24,
        runSpacing: 14,
        children: [
          _detailItem('Status', task.isOverdue ? 'Overdue' : _statusLabel(task.status), statusInfo.color),
          _detailItem('Priority', task.priorityLabel, task.priority == 'critical' ? AppColors.red600 : AppColors.slate900),
          _detailItem('Department', task.department, AppColors.slate900),
          _detailItem('Assigned To', task.assignedToName ?? 'Unknown', AppColors.slate900),
          _detailItem('Created By', task.assignedByName ?? 'Unknown', AppColors.slate900),
          _detailItem('Due Date', _fmtDate(task.dueDate), task.isOverdue ? AppColors.red600 : AppColors.slate900),
          if (task.visibility == 'md_private') _detailItem('Visibility', 'MD-Private', AppColors.slate700),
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
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }

  String _fmtDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

class _StatusStyle {
  final Color color;
  final Color bg;
  final IconData icon;
  _StatusStyle(this.color, this.bg, this.icon);
}
