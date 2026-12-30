import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../backend/department_service.dart';
import '../../backend/employee_service.dart';
import '../../backend/finance_service.dart';
import '../../backend/personal_reminder_service.dart';
import '../../backend/query_service.dart';
import '../../backend/supabase_client.dart';
import '../../backend/task_read_service.dart';
import '../../backend/task_service.dart';
import '../../models/department_model.dart';
import '../../models/employee_model.dart';
import '../../models/query_model.dart';
import '../../models/task_model.dart';
import '../../theme/app_theme.dart';
import '../../utils/task_sync_helper.dart';
import '../../utils/web_url_helper.dart';
import '../tasks/query_widgets.dart';
import '../tasks/reopen_notes.dart';
import 'finance_dialog.dart';
import 'personal_reminders_dialog.dart';

class DashboardView extends StatefulWidget {
  final EmployeeModel user;

  const DashboardView({super.key, required this.user});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> with SingleTickerProviderStateMixin {
  final _taskService = TaskService();
  final _queryService = QueryService();
  final _taskReadService = TaskReadService();

  final _financeService = FinanceService();

  Map<String, int> _counts = {};
  int _financePending = 0;
  final _personalReminderService = PersonalReminderService();
  Map<String, int> _personalPending = {};
  List<Map<String, dynamic>> _deptStats = [];
  bool _loading = true;

  /// The MD and GM share the reminder lists behind the summary cards.
  bool get _isExec => widget.user.isMD || widget.user.isGM;

  final Set<int> _expandedRows = {};
  final Map<int, List<TaskModel>> _rowTasks = {};
  final Map<int, Map<String, QueryModel>> _rowQueryMap = {};
  final Set<int> _loadingRows = {};
  final Map<int, Set<String>> _selectedShareTasks = {};
  RealtimeChannel? _tasksChannel;
  TaskSyncBus? _syncBus;
  Timer? _pollTimer;

  // Performance matrix shows either open/unverified tasks or the Completed bucket
  bool _showCompleted = false;
  final Set<String> _verifyingTasks = {};

  // Performance matrix search
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  bool _searchTasksReady = false;
  bool _searchFetching = false;
  final Set<int> _searchCollapsedRows = {};

  Map<String, int> _unreadByDept = {};
  late AnimationController _blinkCtrl;

  @override
  void initState() {
    super.initState();
    _blinkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);
    _loadReadIds();
    _loadData();
    _syncBus = TaskSyncBus((_) => _refreshLive());
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) => _refreshLive());
    _tasksChannel = supabase
        .channel('dashboard-tasks-sync')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'tasks',
          callback: (_) => _refreshLive(),
        )
        .subscribe();
  }

  Future<void> _loadReadIds() async {
    try {
      final counts = await _taskReadService.getUnreadCountsByDepartment();
      if (mounted) setState(() => _unreadByDept = counts);
    } catch (_) {}
  }

  Future<void> _markTaskRead(TaskModel task) async {
    if (task.isRead) return;
    if (task.assignedTo != widget.user.id) return;
    setState(() {
      final dept = task.department;
      if ((_unreadByDept[dept] ?? 0) > 0) {
        _unreadByDept[dept] = _unreadByDept[dept]! - 1;
      }
    });
    try {
      await _taskReadService.markTaskRead(task.id);
    } catch (_) {}
    _refreshLive();
  }

  void _refreshLive() {
    if (!mounted) return;
    _loadReadIds();
    _loadData();
    if (_searchQuery.isNotEmpty) {
      _loadSearchTasks();
      return;
    }
    for (final rowIdx in _expandedRows.toList()) {
      if (rowIdx < _deptStats.length) {
        _loadRowTasks(rowIdx, _deptStats[rowIdx], silent: true);
      }
    }
  }

  @override
  void dispose() {
    _blinkCtrl.dispose();
    _searchCtrl.dispose();
    _pollTimer?.cancel();
    _syncBus?.dispose();
    if (_tasksChannel != null) {
      supabase.removeChannel(_tasksChannel!);
    }
    super.dispose();
  }

  Future<void> _loadReminderCounts() async {
    if (!_isExec) return;
    // Separately, so one failing does not hide the other
    await Future.wait([
      _financeService.getPendingCount().then((count) {
        if (mounted) setState(() => _financePending = count);
      }).catchError((_) {}),
      _personalReminderService.getPendingCounts().then((counts) {
        if (mounted) setState(() => _personalPending = counts);
      }).catchError((_) {}),
    ]);
  }

  Future<void> _loadData() async {
    _loadReminderCounts();
    final showCompleted = _showCompleted;
    try {
      final results = await Future.wait([
        _taskService.getDashboardCounts(widget.user.id),
        _taskService.getDepartmentStats(verified: showCompleted),
        _queryService.getOpenQueryStatsByDepartment(),
      ]);
      if (!mounted || showCompleted != _showCompleted) return;
      final deptStats = results[1] as List<Map<String, dynamic>>;
      final queryStats = results[2] as Map<String, DeptQueryInfo>;

      for (final stat in deptStats) {
        final dept = stat['department'] as String;
        final qInfo = queryStats[dept];
        if (qInfo != null && !showCompleted) {
          stat['depends'] = qInfo.depends;
          stat['depend_reason'] = qInfo.reason;
        }
      }

      setState(() {
        _counts = results[0] as Map<String, int>;
        _deptStats = deptStats;
        _loading = false;
      });
    } catch (_) {
      if (mounted && showCompleted == _showCompleted) setState(() => _loading = false);
    }
  }

  void _toggleCompletedView() {
    setState(() {
      _showCompleted = !_showCompleted;
      _loading = true;
      _expandedRows.clear();
      _rowTasks.clear();
      _rowQueryMap.clear();
      _loadingRows.clear();
      _selectedShareTasks.clear();
      _searchCollapsedRows.clear();
      _searchTasksReady = false;
    });
    _loadData();
    if (_searchQuery.isNotEmpty) _loadSearchTasks();
  }

  Future<void> _verifyTask(TaskModel task) async {
    if (!_verifyingTasks.add(task.id)) return;
    setState(() {});
    String? error;
    try {
      await _taskService.verifyTask(task.id);
      _syncBus?.notify(task.id);
    } catch (e) {
      error = e is PostgrestException ? e.message : '$e';
    }
    if (!mounted) return;
    setState(() {
      _verifyingTasks.remove(task.id);
      if (error == null && !_showCompleted) {
        for (final tasks in _rowTasks.values) {
          tasks.removeWhere((t) => t.id == task.id);
        }
      }
    });
    _refreshLive();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(error == null ? '"${task.title}" verified and moved to Completed' : 'Failed to verify: $error'),
      backgroundColor: error == null ? AppColors.emerald700 : AppColors.red600,
      behavior: SnackBarBehavior.floating,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final roleHeading = widget.user.isMD
        ? 'Managing Director Executive Dashboard'
        : widget.user.isGM
            ? 'General Manager Operations Dashboard'
            : widget.user.isHOD
                ? 'Department Dashboard'
                : 'My Operational Workspace';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1440),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _headerRow(roleHeading),
            const SizedBox(height: 24),
            _summaryCards(),
            const SizedBox(height: 24),
            if (widget.user.isMD || widget.user.isGM) _departmentPerformanceTable(),
          ],
        ),
      ),
    );
  }

  Widget _headerRow(String heading) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                heading,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.slate900,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${widget.user.fullName} · ${widget.user.roleName} · Live database metrics (Asia/Kolkata)',
                style: const TextStyle(fontSize: 13, color: AppColors.slate600),
              ),
            ],
          ),
        ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
          )
        else
          IconButton(
            onPressed: () {
              setState(() => _loading = true);
              _loadData();
            },
            icon: const Icon(Icons.refresh, size: 18, color: AppColors.slate500),
            tooltip: 'Refresh',
          ),
      ],
    );
  }

  Widget _summaryCards() {
    final financeCritical = _counts['finance_critical'] ?? 0;
    final meetings = _counts['meetings'] ?? 0;
    final personalTasks = (_isExec ? _personalPending : _counts)['personal_tasks'] ?? 0;
    final clients = (_isExec ? _personalPending : _counts)['clients'] ?? 0;
    final followUps = (_isExec ? _personalPending : _counts)['follow_ups'] ?? 0;

    final cards = [
      if (_isExec)
        _CardData('Finance', '$_financePending', _financePending == 0 ? 'No pending finance entries' : '$_financePending pending finance entr${_financePending == 1 ? 'y' : 'ies'}', Icons.account_balance_wallet_outlined, AppColors.emerald700, const Color(0xFFD1FAE5), 'finance')
      else
        _CardData('Finance', '$financeCritical', financeCritical == 0 ? 'No critical finance tasks' : '$financeCritical critical priority task${financeCritical == 1 ? '' : 's'}', Icons.account_balance_wallet_outlined, AppColors.emerald700, const Color(0xFFD1FAE5), 'finance_critical'),
      _CardData('Meetings & Appointments', '$meetings', meetings == 0 ? 'No scheduled meetings' : 'Scheduled this week', Icons.event_outlined, AppColors.blue700, const Color(0xFFDBEAFE), 'meetings'),
      _CardData('Personal Tasks', '$personalTasks', personalTasks == 0 ? 'No personal tasks' : '$personalTasks pending task${personalTasks == 1 ? '' : 's'}', Icons.task_alt_outlined, const Color(0xFFB45309), const Color(0xFFFEF3C7), 'personal_tasks'),
      _CardData('Clients', '$clients', clients == 0 ? 'No client tasks' : '$clients pending', Icons.people_outline, AppColors.slate900, AppColors.slate100, 'clients'),
      _CardData('Follow Ups', '$followUps', followUps == 0 ? 'All caught up' : '$followUps pending follow up${followUps == 1 ? '' : 's'}', Icons.replay_outlined, AppColors.red600, const Color(0xFFFEE2E2), 'follow_ups'),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 900
            ? 5
            : constraints.maxWidth >= 600
                ? 3
                : 2;
        return Wrap(
          spacing: 14,
          runSpacing: 14,
          children: cards.map((card) {
            final w = (constraints.maxWidth - (cols - 1) * 14) / cols;
            return SizedBox(
              width: w,
              child: _summaryCard(card),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _summaryCard(_CardData card) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () => _showCardDetailDialog(card),
        borderRadius: BorderRadius.circular(10),
        hoverColor: card.iconBg.withAlpha(60),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.slate200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: card.iconBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(card.icon, size: 18, color: card.valueColor),
                  ),
                  const Spacer(),
                  const Icon(Icons.arrow_forward_ios, size: 12, color: AppColors.slate400),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                card.value,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'monospace',
                  color: card.valueColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                card.label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.slate900,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                card.subtext,
                style: const TextStyle(fontSize: 11, color: AppColors.slate500),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showCardDetailDialog(_CardData card) async {
    if (card.cardType == 'finance') {
      await showDialog(context: context, builder: (_) => FinanceDialog(user: widget.user));
      _loadReminderCounts();
      return;
    }
    if (_isExec && const {'personal_tasks', 'clients', 'follow_ups'}.contains(card.cardType)) {
      await showDialog(
        context: context,
        builder: (_) => PersonalRemindersDialog(
          user: widget.user,
          category: card.cardType,
          title: card.label,
          icon: card.icon,
          color: card.valueColor,
          iconBg: card.iconBg,
        ),
      );
      _loadReminderCounts();
      return;
    }
    showDialog(
      context: context,
      builder: (ctx) => _CardDetailDialog(
        cardLabel: card.label,
        cardType: card.cardType,
        cardColor: card.valueColor,
        cardIcon: card.icon,
        userId: widget.user.id,
        taskService: _taskService,
      ),
    );
  }

  void _onSearchChanged(String value) {
    final query = value.trim().toLowerCase();
    if (query == _searchQuery) return;
    final started = _searchQuery.isEmpty;
    setState(() {
      _searchQuery = query;
      _searchCollapsedRows.clear();
      if (started) _searchTasksReady = false;
    });
    if (started) _loadSearchTasks();
  }

  /// Loads the tasks of every row, since child tasks are otherwise only
  /// fetched when a row is expanded.
  Future<void> _loadSearchTasks() async {
    if (_searchFetching) return;
    _searchFetching = true;
    final showCompleted = _showCompleted;
    try {
      final (tasks, openQueries) = await (
        _taskService.getAllTasks(),
        _queryService.getOpenQueries(),
      ).wait;
      if (!mounted || showCompleted != _showCompleted) return;
      final queryByTask = {for (final q in openQueries) q.taskId: q};
      setState(() {
        for (var i = 0; i < _deptStats.length; i++) {
          final stat = _deptStats[i];
          final execId = stat['isExecutive'] == true ? stat['userId'] : null;
          final rowTasks = tasks
              .where((t) => t.isVerified == showCompleted && t.department == stat['department'] && (execId == null || t.assignedTo == execId))
              .toList();
          _rowTasks[i] = rowTasks;
          _rowQueryMap[i] = {
            for (final t in rowTasks)
              if (queryByTask[t.id] != null) t.id: queryByTask[t.id]!,
          };
        }
        _searchTasksReady = true;
      });
    } catch (_) {
      // The live refresh timer retries while a search is active.
    } finally {
      _searchFetching = false;
      // The view was switched mid-request: fetch again for the new one.
      if (mounted && showCompleted != _showCompleted && _searchQuery.isNotEmpty) _loadSearchTasks();
    }
  }

  bool _rowMatchesSearch(Map<String, dynamic> stat) =>
      [stat['department'], stat['depends'], stat['depend_reason']]
          .any((v) => v is String && v.toLowerCase().contains(_searchQuery));

  /// Child tasks of a row matching the search on any column shown in the table.
  List<TaskModel> _matchingTasks(int index) {
    if (_searchQuery.isEmpty || !_searchTasksReady) return const [];
    return (_rowTasks[index] ?? const <TaskModel>[]).where((t) {
      final q = _rowQueryMap[index]?[t.id];
      final due = t.dueDate;
      return [
        t.title,
        t.description,
        t.isOverdue ? 'overdue' : t.status.replaceAll('_', ' '),
        '${due.day.toString().padLeft(2, '0')}/${due.month.toString().padLeft(2, '0')}/${due.year}',
        q?.assignedToDepartment,
        q?.assignedToName,
        q?.reason,
      ].any((v) => v != null && v.toLowerCase().contains(_searchQuery));
    }).toList();
  }

  Widget _searchField() {
    OutlineInputBorder border(Color color) =>
        OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: color));

    return TextField(
      controller: _searchCtrl,
      onChanged: _onSearchChanged,
      style: const TextStyle(fontSize: 12, color: AppColors.slate900),
      decoration: InputDecoration(
        isDense: true,
        hintText: 'Search departments or task titles',
        hintStyle: const TextStyle(fontSize: 12, color: AppColors.slate400),
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        prefixIcon: const Icon(Icons.search, size: 16, color: AppColors.slate500),
        prefixIconConstraints: const BoxConstraints(minWidth: 34, minHeight: 34),
        suffixIcon: _searchCtrl.text.isEmpty
            ? null
            : IconButton(
                onPressed: () {
                  _searchCtrl.clear();
                  _onSearchChanged('');
                },
                icon: const Icon(Icons.close, size: 14, color: AppColors.slate500),
                tooltip: 'Clear search',
                padding: EdgeInsets.zero,
              ),
        suffixIconConstraints: const BoxConstraints(minWidth: 34, minHeight: 34),
        enabledBorder: border(AppColors.slate200),
        focusedBorder: border(AppColors.blue700),
      ),
    );
  }

  void _toggleRowExpansion(int index) {
    // Rows opened by the search collapse independently of the normal state.
    if (_matchingTasks(index).isNotEmpty) {
      setState(() {
        if (!_searchCollapsedRows.remove(index)) _searchCollapsedRows.add(index);
      });
      return;
    }
    final stat = _deptStats[index];
    if (_expandedRows.contains(index)) {
      setState(() => _expandedRows.remove(index));
    } else {
      setState(() => _expandedRows.add(index));
      if (!_rowTasks.containsKey(index)) {
        _loadRowTasks(index, stat);
      }
    }
  }

  Future<void> _loadRowTasks(int index, Map<String, dynamic> stat, {bool silent = false}) async {
    final showCompleted = _showCompleted;
    if (!silent) {
      setState(() => _loadingRows.add(index));
    }
    try {
      List<TaskModel> tasks;
      if (stat['isExecutive'] == true && stat['userId'] != null) {
        final assigned = await _taskService.getTasksAssignedTo(stat['userId'] as String);
        tasks = assigned.where((t) => t.department == stat['department']).toList();
      } else {
        tasks = await _taskService.getTasksByDepartment(stat['department'] as String);
      }
      tasks = tasks.where((t) => t.isVerified == showCompleted).toList();
      final taskIds = tasks.map((t) => t.id).toSet();
      final openQueries = await _queryService.getOpenQueries();
      final qMap = <String, QueryModel>{};
      for (final q in openQueries) {
        if (taskIds.contains(q.taskId)) {
          qMap[q.taskId] = q;
        }
      }
      if (!mounted || showCompleted != _showCompleted) return;
      setState(() {
        _rowTasks[index] = tasks;
        _rowQueryMap[index] = qMap;
        _loadingRows.remove(index);
      });
    } catch (_) {
      if (mounted && showCompleted == _showCompleted) setState(() => _loadingRows.remove(index));
    }
  }

  Widget _departmentPerformanceTable() {
    const normalHeaderStyle = TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate600);
    const highlightHeaderStyle = TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.slate700);

    Widget headerCell(String text, {bool center = false, TextStyle? style}) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: center ? Center(child: Text(text, style: style ?? normalHeaderStyle)) : Text(text, style: style ?? normalHeaderStyle),
      );
    }

    final searching = _searchQuery.isNotEmpty;
    final matches = <int, List<TaskModel>>{
      if (searching)
        for (var i = 0; i < _deptStats.length; i++) i: _matchingTasks(i),
    };
    final visibleRows = _deptStats
        .asMap()
        .entries
        .where((e) => !searching || matches[e.key]!.isNotEmpty || _rowMatchesSearch(e.value))
        .toList();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: LayoutBuilder(builder: (context, constraints) {
              final title = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _showCompleted ? 'Completed Tasks' : 'Department Performance Matrix',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.slate900),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _showCompleted
                        ? 'Completed tasks verified by the MD or GM'
                        : _deptStats.isEmpty && !_loading
                            ? 'No tasks created yet — create your first task above'
                            : 'Live task delivery and dependency tracking across active departments',
                    style: const TextStyle(fontSize: 12, color: AppColors.slate500),
                  ),
                ],
              );
              final controls = Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(width: 260, child: _searchField()),
                  OutlinedButton.icon(
                    onPressed: _toggleCompletedView,
                    icon: Icon(_showCompleted ? Icons.arrow_back : Icons.verified_outlined, size: 14),
                    label: Text(_showCompleted ? 'Back to Matrix' : 'Completed Tasks'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _showCompleted ? AppColors.slate700 : AppColors.emerald700,
                      side: BorderSide(color: _showCompleted ? AppColors.slate200 : AppColors.emerald200),
                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                  ),
                  TextButton(
                    onPressed: () {},
                    child: const Text('View Full Reports', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.blue700)),
                  ),
                ],
              );
              if (constraints.maxWidth < 860) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [title, const SizedBox(height: 12), controls],
                );
              }
              return Row(children: [Expanded(child: title), const SizedBox(width: 12), controls]);
            }),
          ),
          if (_loading)
            const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
          else if (_deptStats.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.inbox_outlined, size: 40, color: AppColors.slate300),
                    const SizedBox(height: 8),
                    const Text('No department data yet', style: TextStyle(fontSize: 13, color: AppColors.slate500)),
                    const SizedBox(height: 4),
                    Text('Tasks you create will show up here by department', style: TextStyle(fontSize: 12, color: AppColors.slate400)),
                  ],
                ),
              ),
            )
          else
            Column(
              children: [
                // Header row
                Container(
                  decoration: const BoxDecoration(
                    color: AppColors.slate50,
                    border: Border(top: BorderSide(color: AppColors.slate200)),
                  ),
                  child: Row(
                    children: [
                      Expanded(flex: 18, child: headerCell('Department / Role')),
                      Expanded(flex: 6, child: headerCell('Total', center: true)),
                      Expanded(flex: 8, child: headerCell('Completed', center: true)),
                      Expanded(flex: 9, child: headerCell('Pending', center: true, style: highlightHeaderStyle)),
                      Expanded(flex: 15, child: headerCell('Depends', style: highlightHeaderStyle)),
                      Expanded(flex: 16, child: headerCell('Reason', style: highlightHeaderStyle)),
                      Expanded(flex: 7, child: headerCell('Overdue', center: true)),
                    ],
                  ),
                ),
                // Data rows
                if (visibleRows.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: Text(
                        _searchTasksReady ? 'No departments or tasks match "${_searchCtrl.text.trim()}"' : 'Searching tasks…',
                        style: const TextStyle(fontSize: 13, color: AppColors.slate500),
                      ),
                    ),
                  ),
                ...visibleRows.map((entry) {
                  final i = entry.key;
                  final r = entry.value;
                  final isExec = r['isExecutive'] == true;
                  final isEven = i.isEven;
                  final matchedTasks = matches[i] ?? const <TaskModel>[];
                  final isExpanded = matchedTasks.isNotEmpty ? !_searchCollapsedRows.contains(i) : (r['total'] as int) > 0 && _expandedRows.contains(i);
                  final rowBg = isExec ? const Color(0xFFF0F4FF) : isEven ? Colors.white : const Color(0xFFFAFAFA);
                  final total = r['total'] as int;
                  final completed = r['completed'] as int;
                  final pending = r['pending'] as int;
                  final overdue = r['overdue'] as int;
                  final depends = r['depends'] as String;
                  final reason = r['depend_reason'] as String;
                  final hasDep = depends != '—';
                  final deptName = r['department'] as String;
                  final unreadCount = _showCompleted ? 0 : _unreadByDept[deptName] ?? 0;

                  return Column(
                    children: [
                      InkWell(
                        onTap: total > 0 ? () => _toggleRowExpansion(i) : null,
                        child: Container(
                          decoration: BoxDecoration(
                            color: isExpanded ? (isExec ? const Color(0xFFE0E7FF) : const Color(0xFFEFF6FF)) : rowBg,
                            border: const Border(top: BorderSide(color: AppColors.slate100)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                flex: 18,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (total > 0) ...[
                                        Icon(
                                          isExpanded ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_right,
                                          size: 18,
                                          color: isExec ? AppColors.blue700 : AppColors.slate500,
                                        ),
                                        const SizedBox(width: 4),
                                      ] else
                                        const SizedBox(width: 22),
                                      if (isExec) ...[
                                        Icon(
                                          r['department'] == 'Managing Director' ? Icons.shield_outlined : Icons.military_tech_outlined,
                                          size: 14,
                                          color: AppColors.blue700,
                                        ),
                                        const SizedBox(width: 6),
                                      ],
                                      Flexible(
                                        child: Text(
                                          deptName,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: isExec ? FontWeight.w700 : FontWeight.w600,
                                            color: isExec ? AppColors.blue800 : AppColors.slate900,
                                          ),
                                        ),
                                      ),
                                      if (unreadCount > 0) ...[
                                        const SizedBox(width: 8),
                                        AnimatedBuilder(
                                          animation: _blinkCtrl,
                                          builder: (context, _) => Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: Color.lerp(AppColors.red600, const Color(0xFFDC2626), _blinkCtrl.value),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: Text(
                                              '$unreadCount NEW',
                                              style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Colors.white),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 6,
                                child: Center(child: Text('$total', style: const TextStyle(fontSize: 13, fontFamily: 'monospace', color: AppColors.slate700))),
                              ),
                              Expanded(
                                flex: 8,
                                child: Center(child: Text('$completed', style: const TextStyle(fontSize: 13, fontFamily: 'monospace', fontWeight: FontWeight.w600, color: AppColors.emerald700))),
                              ),
                              Expanded(
                                flex: 9,
                                child: Center(
                                  child: Text(
                                    '$pending',
                                    style: TextStyle(
                                      fontSize: 13, fontFamily: 'monospace',
                                      fontWeight: pending > 0 ? FontWeight.w700 : FontWeight.w400,
                                      color: pending > 0 ? const Color(0xFF92400E) : AppColors.slate400,
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 15,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  child: hasDep
                                      ? _dependsChip(depends)
                                      : const Text('—', style: TextStyle(fontSize: 12, color: AppColors.slate400)),
                                ),
                              ),
                              Expanded(
                                flex: 16,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  child: Text(
                                    reason,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: reason == '—' ? AppColors.slate400 : const Color(0xFF92400E),
                                      fontStyle: reason == '—' ? FontStyle.normal : FontStyle.italic,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 2,
                                  ),
                                ),
                              ),
                              Expanded(
                                flex: 7,
                                child: Center(
                                  child: overdue > 0
                                      ? Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                          decoration: BoxDecoration(
                                            color: AppColors.red50,
                                            borderRadius: BorderRadius.circular(4),
                                            border: Border.all(color: AppColors.red200),
                                          ),
                                          child: Text('$overdue', style: const TextStyle(fontSize: 12, fontFamily: 'monospace', fontWeight: FontWeight.w700, color: AppColors.red600)),
                                        )
                                      : const Text('—', style: TextStyle(fontSize: 12, color: AppColors.slate400)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      // Expanded task list
                      if (isExpanded)
                        _expandedTaskSection(i, r, matchedTasks),
                    ],
                  );
                }),
              ],
            ),
        ],
      ),
    );
  }

  Widget _expandedTaskSection(int index, Map<String, dynamic> stat, List<TaskModel> matchedTasks) {
    if (matchedTasks.isEmpty && _loadingRows.contains(index)) {
      return Container(
        color: const Color(0xFFF8FAFC),
        padding: const EdgeInsets.all(20),
        child: const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    }

    final allTasks = _rowTasks[index];
    final tasks = matchedTasks.isNotEmpty ? matchedTasks : allTasks;
    if (allTasks == null || tasks == null || tasks.isEmpty) {
      return Container(
        color: const Color(0xFFF8FAFC),
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 40),
        child: const Text('No tasks found', style: TextStyle(fontSize: 12, color: AppColors.slate400)),
      );
    }

    // Room for the Verify button next to the view icon
    final actionWidth = tasks.any((t) => t.isCompleted && !t.isVerified) ? 122.0 : 44.0;
    final deptName = stat['department'] as String? ?? 'Department';
    final canShare = (widget.user.isMD || widget.user.isGM) &&
        stat['isExecutive'] != true &&
        deptName != 'Managing Director' &&
        deptName != 'General Manager';
    final selectedIds = _selectedShareTasks[index] ?? <String>{};
    final selectedTasks = tasks.where((t) => selectedIds.contains(t.id)).toList();

    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAFC),
        border: Border(top: BorderSide(color: AppColors.slate200, width: 0.5)),
      ),
      padding: const EdgeInsets.fromLTRB(32, 12, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Department name — vertical spanning cell
                  Container(
                    width: 120,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF2FF),
                      borderRadius: const BorderRadius.only(topLeft: Radius.circular(6), bottomLeft: Radius.circular(6)),
                      border: Border.all(color: AppColors.slate200),
                    ),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.groups_outlined, size: 18, color: AppColors.blue700),
                            const SizedBox(height: 6),
                            Text(
                              deptName,
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.blue800),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              tasks.length < allTasks.length
                                  ? '${tasks.length} of ${allTasks.length} tasks'
                                  : '${tasks.length} task${tasks.length == 1 ? '' : 's'}',
                              style: const TextStyle(fontSize: 10, color: AppColors.slate500),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Task table
                  Expanded(
                    child: AnimatedBuilder(
                      animation: _blinkCtrl,
                      builder: (context, _) => Table(
                      border: TableBorder(
                        top: const BorderSide(color: AppColors.slate200),
                        bottom: const BorderSide(color: AppColors.slate200),
                        right: const BorderSide(color: AppColors.slate200),
                        horizontalInside: const BorderSide(color: AppColors.slate100),
                      ),
                      columnWidths: canShare
                          ? {
                              0: const FlexColumnWidth(0.3),
                              1: const FlexColumnWidth(0.7),
                              2: const FlexColumnWidth(2.0),
                              3: const FlexColumnWidth(0.7),
                              4: const FlexColumnWidth(1.0),
                              5: const FlexColumnWidth(1.0),
                              6: const FixedColumnWidth(92),
                              7: FixedColumnWidth(actionWidth),
                            }
                          : {
                              0: const FlexColumnWidth(0.3),
                              1: const FlexColumnWidth(0.7),
                              2: const FlexColumnWidth(2.1),
                              3: const FlexColumnWidth(0.7),
                              4: const FlexColumnWidth(1.0),
                              5: const FlexColumnWidth(1.1),
                              6: FixedColumnWidth(actionWidth),
                            },
                      children: [
                        TableRow(
                          decoration: const BoxDecoration(color: AppColors.slate50),
                          children: [
                            _subHeaderCell('S.No'),
                            _subHeaderCell('Date'),
                            _subHeaderCell('Title'),
                            _subHeaderCell('Status'),
                            _subHeaderCell('Depends'),
                            _subHeaderCell('Reason'),
                            if (canShare)
                              TableCell(
                                verticalAlignment: TableCellVerticalAlignment.middle,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                                  child: SizedBox(
                                    height: 26,
                                    child: ElevatedButton.icon(
                                      onPressed: selectedTasks.isEmpty
                                          ? null
                                          : () => _showShareTaskDialog(deptName, selectedTasks),
                                      icon: const Icon(Icons.share_outlined, size: 12),
                                      label: Text(selectedTasks.isEmpty ? 'Share' : 'Share (${selectedTasks.length})'),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF16A34A),
                                        foregroundColor: Colors.white,
                                        disabledBackgroundColor: AppColors.slate200,
                                        disabledForegroundColor: AppColors.slate400,
                                        padding: const EdgeInsets.symmetric(horizontal: 8),
                                        textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                                        elevation: 0,
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            _subHeaderCell(''),
                          ],
                        ),
                        ...tasks.asMap().entries.map((e) {
                          final idx = e.key;
                          final t = e.value;
                          final unread = !t.isRead && !t.isVerified;
                          final sColor = t.isOverdue ? AppColors.red600 : t.status == 'completed' ? AppColors.emerald700 : t.status == 'in_progress' ? AppColors.blue700 : const Color(0xFFB45309);
                          final qMap = _rowQueryMap[index] ?? {};
                          final query = qMap[t.id];
                          final depDept = query?.assignedToDepartment;
                          final depName = query?.assignedToName;
                          final depReason = query?.reason;
                          final hasDep = query != null;
                          final dependsText = hasDep
                              ? (depDept != null && depDept.isNotEmpty
                                  ? (depName != null && depName.isNotEmpty ? '$depDept ($depName)' : depDept)
                                  : (depName ?? ''))
                              : '—';

                          final normalBg = idx.isEven ? Colors.white : const Color(0xFFFAFAFA);
                          final rowBgColor = unread
                              ? Color.lerp(const Color(0xFFFEE2E2), const Color(0xFFFCA5A5), _blinkCtrl.value)!
                              : normalBg;

                          return TableRow(
                            decoration: BoxDecoration(color: rowBgColor),
                            children: [
                              _subDataCell(Text('${idx + 1}', style: const TextStyle(fontSize: 11, color: AppColors.slate600)), center: true),
                              _subDataCell(Text(
                                '${t.dueDate.day.toString().padLeft(2, '0')}/${t.dueDate.month.toString().padLeft(2, '0')}/${t.dueDate.year}',
                                style: TextStyle(fontSize: 10, fontFamily: 'monospace', color: t.isOverdue ? AppColors.red600 : AppColors.slate700),
                              )),
                              _subDataCell(Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      if (unread) ...[
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                          margin: const EdgeInsets.only(right: 6),
                                          decoration: BoxDecoration(
                                            color: AppColors.red600,
                                            borderRadius: BorderRadius.circular(3),
                                          ),
                                          child: const Text('NEW', style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: Colors.white)),
                                        ),
                                      ],
                                      Flexible(child: Text(t.title, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.slate900), maxLines: 2, overflow: TextOverflow.ellipsis)),
                                    ],
                                  ),
                                  if (t.description != null && t.description!.isNotEmpty)
                                    Text(t.description!, style: const TextStyle(fontSize: 10, color: AppColors.slate500), maxLines: 1, overflow: TextOverflow.ellipsis),
                                ],
                              )),
                              _subDataCell(
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                  decoration: BoxDecoration(color: sColor.withAlpha(20), borderRadius: BorderRadius.circular(4)),
                                  child: Text(
                                    t.isOverdue ? 'Overdue' : t.status == 'pending' ? 'Pending' : t.status == 'in_progress' ? 'In Progress' : t.status == 'completed' ? 'Completed' : t.status,
                                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: sColor),
                                    textAlign: TextAlign.center,
                                  ),
                                ),
                                center: true,
                              ),
                              _subDataCell(
                                hasDep
                                    ? Text(dependsText, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: AppColors.blue800), maxLines: 2, overflow: TextOverflow.ellipsis)
                                    : const Text('—', style: TextStyle(fontSize: 11, color: AppColors.slate400)),
                              ),
                              _subDataCell(Text(
                                depReason ?? '—',
                                style: TextStyle(fontSize: 10, color: hasDep ? const Color(0xFF92400E) : AppColors.slate400, fontStyle: hasDep ? FontStyle.italic : FontStyle.normal),
                                maxLines: 2, overflow: TextOverflow.ellipsis,
                              )),
                              if (canShare)
                                _subDataCell(
                                  Checkbox(
                                    value: selectedIds.contains(t.id),
                                    onChanged: (checked) {
                                      setState(() {
                                        final set = _selectedShareTasks.putIfAbsent(index, () => <String>{});
                                        if (checked == true) {
                                          set.add(t.id);
                                        } else {
                                          set.remove(t.id);
                                        }
                                      });
                                    },
                                    visualDensity: VisualDensity.compact,
                                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  center: true,
                                ),
                              _subDataCell(
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (t.isCompleted && !t.isVerified) ...[
                                      SizedBox(
                                        height: 26,
                                        child: ElevatedButton(
                                          onPressed: _verifyingTasks.contains(t.id) ? null : () => _verifyTask(t),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppColors.emerald700,
                                            foregroundColor: Colors.white,
                                            minimumSize: const Size(0, 26),
                                            padding: const EdgeInsets.symmetric(horizontal: 10),
                                            textStyle: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                                            elevation: 0,
                                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                                          ),
                                          child: const Text('Verify'),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                    ],
                                    IconButton(
                                  onPressed: () {
                                    _markTaskRead(t);
                                    _showTaskDetailPopup(t);
                                  },
                                  icon: const Icon(Icons.visibility_outlined, size: 15, color: AppColors.blue700),
                                  tooltip: 'View task details',
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                                  style: IconButton.styleFrom(
                                    backgroundColor: AppColors.blue50,
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                  ),
                                ),
                                  ],
                                ),
                                center: true,
                              ),
                            ],
                          );
                        }),
                      ],
                    )),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _subHeaderCell(String text) {
    return TableCell(
      verticalAlignment: TableCellVerticalAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Text(text, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.slate600)),
      ),
    );
  }

  Widget _subDataCell(Widget child, {bool center = false}) {
    return TableCell(
      verticalAlignment: TableCellVerticalAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: center ? Center(child: child) : child,
      ),
    );
  }

  Widget _dependsChip(String depends) {
    final parenIdx = depends.indexOf('(');
    if (parenIdx == -1) {
      return Text(depends, style: const TextStyle(fontSize: 12, color: AppColors.blue700, fontWeight: FontWeight.w500));
    }
    final dept = depends.substring(0, parenIdx).trim();
    final name = depends.substring(parenIdx + 1).replaceAll(')', '').trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(dept, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.blue800)),
        Text(name, style: const TextStyle(fontSize: 11, color: AppColors.blue600)),
      ],
    );
  }

  void _showTaskDetailPopup(TaskModel task) {
    showDialog(
      context: context,
      builder: (_) => _DashboardTaskDetailDialog(
        task: task,
        currentUser: widget.user,
        taskService: _taskService,
        queryService: _queryService,
        onUpdated: () {
          _rowTasks.clear();
          _rowQueryMap.clear();
          _expandedRows.clear();
          _searchTasksReady = false;
          _loadData();
          if (_searchQuery.isNotEmpty) _loadSearchTasks();
        },
      ),
    );
  }

  String _toSlug(String input) {
    final cleaned = input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return cleaned.isEmpty ? 'item' : cleaned;
  }

  Future<void> _showShareTaskDialog(String deptName, List<TaskModel> selectedTasks) async {
    final nameCtl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    String? generatedLink;
    String recipientName = '';

    await showDialog<void>(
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
                          color: const Color(0xFFDCFCE7),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.share_outlined, size: 18, color: Color(0xFF16A34A)),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Share Department Tasks', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.slate900)),
                            Text('$deptName · ${selectedTasks.length} task${selectedTasks.length == 1 ? '' : 's'} selected', style: const TextStyle(fontSize: 11, color: AppColors.slate500)),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 18, color: AppColors.slate500),
                        onPressed: () => Navigator.of(ctx).pop(),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.slate50,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppColors.slate200),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: selectedTasks
                          .map((t) => Padding(
                                padding: const EdgeInsets.symmetric(vertical: 2),
                                child: Text(
                                  '• ${t.taskCode} — ${t.title}',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.slate700),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ))
                          .toList(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (generatedLink == null) ...[
                    const Text('Recipient Name *', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700)),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: nameCtl,
                      autofocus: true,
                      validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter the person name' : null,
                      style: const TextStyle(fontSize: 13),
                      decoration: const InputDecoration(
                        hintText: 'Which person are you sharing this task with?',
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
                            onPressed: () {
                              if (!formKey.currentState!.validate()) return;
                              recipientName = nameCtl.text.trim();
                              final deptSlug = _toSlug(deptName);
                              final nameSlug = _toSlug(recipientName);
                              final idsParam = selectedTasks.map((t) => t.id).join(',');
                              final origin = Uri.base.origin;
                              setDialogState(() {
                                generatedLink = '$origin/#/$deptSlug/$nameSlug?ids=$idsParam';
                              });
                            },
                            icon: const Icon(Icons.link, size: 14),
                            label: const Text('Confirm & Generate Link'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.blue700,
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ] else ...[
                    Text('Share link for $recipientName:', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700)),
                    const SizedBox(height: 6),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.blue50,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppColors.blue100),
                      ),
                      child: SelectableText(
                        generatedLink!,
                        style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: AppColors.blue800),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.end,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: generatedLink!));
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(
                                content: Text('Link copied to clipboard'),
                                backgroundColor: AppColors.blue700,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                          icon: const Icon(Icons.copy, size: 14),
                          label: const Text('Copy Link'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => openExternalUrl(generatedLink!),
                          icon: const Icon(Icons.open_in_new, size: 14),
                          label: const Text('Open Link'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: () {
                            final taskTitles = selectedTasks.map((t) => '${t.taskCode}: ${t.title}').join(', ');
                            final msg = 'Hi $recipientName, please check your $deptName task(s) ($taskTitles): $generatedLink';
                            final waUrl = 'https://wa.me/?text=${Uri.encodeComponent(msg)}';
                            openExternalUrl(waUrl);
                          },
                          icon: const Icon(Icons.send_rounded, size: 14),
                          label: const Text('Share to WhatsApp'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF16A34A),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    nameCtl.dispose();
  }
}

class _CardDetailDialog extends StatefulWidget {
  final String cardLabel;
  final String cardType;
  final Color cardColor;
  final IconData cardIcon;
  final String userId;
  final TaskService taskService;

  const _CardDetailDialog({
    required this.cardLabel,
    required this.cardType,
    required this.cardColor,
    required this.cardIcon,
    required this.userId,
    required this.taskService,
  });

  @override
  State<_CardDetailDialog> createState() => _CardDetailDialogState();
}

class _CardDetailDialogState extends State<_CardDetailDialog> {
  final _queryService = QueryService();
  List<TaskModel> _tasks = [];
  Map<String, QueryModel> _queryMap = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  Future<void> _loadTasks() async {
    try {
      final tasks = await widget.taskService.getTasksForCard(widget.cardType, widget.userId);
      final taskIds = tasks.map((t) => t.id).toSet();
      final openQueries = await _queryService.getOpenQueries();
      final qMap = <String, QueryModel>{};
      for (final q in openQueries) {
        if (taskIds.contains(q.taskId)) {
          qMap[q.taskId] = q;
        }
      }
      setState(() {
        _tasks = tasks;
        _queryMap = qMap;
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  String _fmtDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  String _statusLabel(String status) {
    switch (status) {
      case 'pending': return 'Pending';
      case 'in_progress': return 'In Progress';
      case 'completed': return 'Completed';
      default: return status;
    }
  }

  Color _statusColor(TaskModel task) {
    if (task.isOverdue) return AppColors.red600;
    switch (task.status) {
      case 'completed': return AppColors.emerald700;
      case 'in_progress': return AppColors.blue700;
      case 'pending': return const Color(0xFFB45309);
      default: return AppColors.slate600;
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final dialogWidth = screenWidth > 900 ? 820.0 : screenWidth * 0.92;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: Container(
        width: dialogWidth,
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(24, 20, 16, 16),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.slate200))),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: widget.cardColor.withAlpha(25), borderRadius: BorderRadius.circular(8)),
                    child: Icon(widget.cardIcon, size: 20, color: widget.cardColor),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.cardLabel, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: widget.cardColor)),
                        Text(
                          _loading ? 'Loading...' : '${_tasks.length} task${_tasks.length == 1 ? '' : 's'}',
                          style: const TextStyle(fontSize: 12, color: AppColors.slate500),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 20, color: AppColors.slate500),
                    style: IconButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
                  ),
                ],
              ),
            ),
            if (_loading)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
            else if (_tasks.isEmpty)
              Padding(
                padding: const EdgeInsets.all(40),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.inbox_outlined, size: 40, color: AppColors.slate300),
                      const SizedBox(height: 8),
                      const Text('No tasks found', style: TextStyle(fontSize: 13, color: AppColors.slate500)),
                      const SizedBox(height: 4),
                      Text('No tasks in the ${widget.cardLabel} category yet', style: const TextStyle(fontSize: 12, color: AppColors.slate400)),
                    ],
                  ),
                ),
              )
            else
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Table(
                    border: TableBorder.all(color: AppColors.slate200, borderRadius: BorderRadius.circular(8)),
                    columnWidths: const {
                      0: FlexColumnWidth(0.4),
                      1: FlexColumnWidth(0.8),
                      2: FlexColumnWidth(2.0),
                      3: FlexColumnWidth(1.0),
                      4: FlexColumnWidth(0.7),
                      5: FlexColumnWidth(1.2),
                      6: FlexColumnWidth(1.2),
                    },
                    children: [
                      TableRow(
                        decoration: const BoxDecoration(
                          color: AppColors.slate50,
                          borderRadius: BorderRadius.only(topLeft: Radius.circular(8), topRight: Radius.circular(8)),
                        ),
                        children: [
                          _headerCell('S.No'),
                          _headerCell('Date'),
                          _headerCell('Title'),
                          _headerCell('Department'),
                          _headerCell('Status'),
                          _headerCell('Depends'),
                          _headerCell('Reason'),
                        ],
                      ),
                      ..._tasks.asMap().entries.map((entry) {
                        final i = entry.key;
                        final task = entry.value;
                        final sColor = _statusColor(task);
                        final rowBg = i.isEven ? Colors.white : const Color(0xFFFAFAFA);
                        final query = _queryMap[task.id];
                        final hasDep = query != null;
                        final depDept = query?.assignedToDepartment;
                        final depName = query?.assignedToName;
                        final depReason = query?.reason;
                        final dependsText = hasDep
                            ? (depDept != null && depDept.isNotEmpty
                                ? (depName != null && depName.isNotEmpty ? '$depDept ($depName)' : depDept)
                                : (depName ?? ''))
                            : '—';

                        return TableRow(
                          decoration: BoxDecoration(color: rowBg),
                          children: [
                            _dataCell(
                              Text('${i + 1}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.slate600)),
                              center: true,
                            ),
                            _dataCell(
                              Text(
                                _fmtDate(task.dueDate),
                                style: TextStyle(fontSize: 11, fontFamily: 'monospace', color: task.isOverdue ? AppColors.red600 : AppColors.slate700, fontWeight: task.isOverdue ? FontWeight.w700 : FontWeight.w400),
                              ),
                            ),
                            _dataCell(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(task.title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate900), maxLines: 2, overflow: TextOverflow.ellipsis),
                                  if (task.description != null && task.description!.isNotEmpty)
                                    Text(task.description!, style: const TextStyle(fontSize: 11, color: AppColors.slate500), maxLines: 1, overflow: TextOverflow.ellipsis),
                                ],
                              ),
                            ),
                            _dataCell(
                              Text(task.department, style: const TextStyle(fontSize: 12, color: AppColors.slate600)),
                            ),
                            _dataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(color: sColor.withAlpha(20), borderRadius: BorderRadius.circular(4)),
                                child: Text(
                                  task.isOverdue ? 'Overdue' : _statusLabel(task.status),
                                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: sColor),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                              center: true,
                            ),
                            _dataCell(
                              hasDep
                                  ? Text(
                                      dependsText,
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppColors.blue800),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    )
                                  : const Text('—', style: TextStyle(fontSize: 12, color: AppColors.slate400)),
                            ),
                            _dataCell(
                              Text(
                                depReason ?? '—',
                                style: TextStyle(fontSize: 11, color: hasDep ? const Color(0xFF92400E) : AppColors.slate400, fontStyle: hasDep ? FontStyle.italic : FontStyle.normal),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        );
                      }),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _headerCell(String text) {
    return TableCell(
      verticalAlignment: TableCellVerticalAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.slate600)),
      ),
    );
  }

  Widget _dataCell(Widget child, {bool center = false}) {
    return TableCell(
      verticalAlignment: TableCellVerticalAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: center ? Center(child: child) : child,
      ),
    );
  }
}

class _CardData {
  final String label;
  final String value;
  final String subtext;
  final IconData icon;
  final Color valueColor;
  final Color iconBg;
  final String cardType;

  _CardData(this.label, this.value, this.subtext, this.icon, this.valueColor, this.iconBg, this.cardType);
}

class _DashboardTaskDetailDialog extends StatefulWidget {
  final TaskModel task;
  final EmployeeModel currentUser;
  final TaskService taskService;
  final QueryService queryService;
  final VoidCallback onUpdated;

  const _DashboardTaskDetailDialog({
    required this.task,
    required this.currentUser,
    required this.taskService,
    required this.queryService,
    required this.onUpdated,
  });

  @override
  State<_DashboardTaskDetailDialog> createState() => _DashboardTaskDetailDialogState();
}

class _DashboardTaskDetailDialogState extends State<_DashboardTaskDetailDialog> {
  static const _amber700 = Color(0xFFB45309);
  late TaskModel _task;
  List<QueryModel> _queries = [];
  bool _loadingQueries = true;
  RealtimeChannel? _taskChannel;
  TaskSyncBus? _syncBus;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _task = widget.task;
    _refreshTask();
    _loadQueries();
    _syncBus = TaskSyncBus((taskId) {
      if (taskId == _task.id) {
        _refreshTask();
      }
    });
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      _refreshTask();
      if (timer.tick % 5 == 0) _loadQueries();
    });
    _taskChannel = supabase
        .channel('task-detail-${widget.task.id}')
        .onPostgresChanges(
          event: PostgresChangeEvent.update,
          schema: 'public',
          table: 'tasks',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'id',
            value: widget.task.id,
          ),
          callback: (_) => _refreshTask(),
        )
        .subscribe();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _syncBus?.dispose();
    if (_taskChannel != null) {
      supabase.removeChannel(_taskChannel!);
    }
    super.dispose();
  }

  Future<void> _refreshTask() async {
    try {
      final latest = await widget.taskService.getTaskById(_task.id);
      if (latest != null && mounted) {
        setState(() => _task = latest);
      }
    } catch (_) {}
  }

  Future<void> _loadQueries() async {
    try {
      final queries = await widget.queryService.getQueriesForTask(_task.id);
      if (mounted) {
        setState(() {
          _queries = queries;
          _loadingQueries = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingQueries = false);
    }
  }

  Future<void> _updateStatus(String newStatus) async {
    // Sending back someone else's task needs a reason; reopening your own does not.
    String? reason;
    if (_task.isCompleted &&
        (widget.currentUser.isMD || widget.currentUser.isGM) &&
        _task.assignedTo != widget.currentUser.id) {
      reason = await showReopenReasonDialog(context, _task);
      if (reason == null) return;
    }
    try {
      if (reason != null) {
        await widget.taskService.reopenTask(_task.id, reason);
      } else {
        await widget.taskService.updateTaskStatus(_task.id, newStatus);
      }
      _syncBus?.notify(_task.id);
      if (mounted) {
        setState(() {
          _task = _task.copyWith(status: newStatus);
        });
        await _refreshTask();
      }
      widget.onUpdated();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update status: $e'), backgroundColor: AppColors.red600, behavior: SnackBarBehavior.floating),
        );
      }
    }
  }

  Future<void> _verify() async {
    try {
      await widget.taskService.verifyTask(_task.id);
      _syncBus?.notify(_task.id);
      await _refreshTask();
      widget.onUpdated();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to verify: ${e is PostgrestException ? e.message : e}'),
            backgroundColor: AppColors.red600,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _toggleChecklistItem(int index) async {
    final updated = List<String>.from(_task.checklist);
    final item = updated[index];
    if (item.startsWith('[x] ')) {
      updated[index] = '[ ] ${item.substring(4)}';
    } else if (item.startsWith('[ ] ')) {
      updated[index] = '[x] ${item.substring(4)}';
    } else {
      updated[index] = '[x] $item';
    }
    setState(() {
      _task = _task.copyWith(checklist: updated);
    });
    try {
      await widget.taskService.updateChecklist(_task.id, updated);
      _syncBus?.notify(_task.id);
      widget.onUpdated();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update checklist: $e'), backgroundColor: AppColors.red600, behavior: SnackBarBehavior.floating),
        );
      }
    }
  }

  Future<void> _showRaiseQueryDialog() async {
    final deptService = DepartmentService();
    final employeeService = EmployeeService();
    List<DepartmentModel> departments = [];
    List<EmployeeModel> employees = [];
    try {
      final results = await Future.wait([
        deptService.getActiveDepartments(),
        employeeService.getAllEmployees(),
      ]);
      departments = results[0] as List<DepartmentModel>;
      employees = (results[1] as List<EmployeeModel>).where((e) => e.isActive).toList();
    } catch (_) {}

    if (!mounted) return;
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
                            Text('On: ${_task.taskCode} — ${_task.title}', style: const TextStyle(fontSize: 11, color: AppColors.slate500), maxLines: 1, overflow: TextOverflow.ellipsis),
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
                      for (final d in departments) {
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
                      for (final e in employees) {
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
                                ? employees.where((e) => e.id == selectedUserId).firstOrNull?.fullName ?? 'Unknown'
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
                              await widget.queryService.createQuery(
                                taskId: _task.id,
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
    reasonCtl.dispose();

    if (result == true) {
      await _loadQueries();
      widget.onUpdated();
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

  String _fmtDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  Widget build(BuildContext context) {
    final openQueries = _queries.where((q) => q.isOpen).toList();
    final sColor = _statusColor(_task);
    final canWork = _task.canBeWorkedOnBy(widget.currentUser.id, widget.currentUser.executiveGroup);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 680),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.slate200),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.slate200))),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_task.taskCode, style: const TextStyle(fontSize: 14, fontFamily: 'monospace', fontWeight: FontWeight.w700, color: AppColors.slate900)),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      color: AppColors.slate500,
                    ),
                  ],
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_task.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.slate900)),
                      if (_task.description != null && _task.description!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(_task.description!, style: const TextStyle(fontSize: 13, color: AppColors.slate600, height: 1.5)),
                      ],
                      ReopenNotesBanner(task: _task),
                      const SizedBox(height: 20),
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
                            _detailItem('Status', _task.isOverdue ? 'Overdue' : _task.isVerified ? 'Verified' : _statusLabel(_task.status), sColor),
                            _detailItem('Priority', _task.priorityLabel, _task.priority == 'critical' ? AppColors.red600 : AppColors.slate900),
                            _detailItem('Department', _task.department, AppColors.slate900),
                            _detailItem('Created By', _task.assignedByName ?? 'Unknown', AppColors.slate900),
                            _detailItem('Due Date', _fmtDate(_task.dueDate), _task.isOverdue ? AppColors.red600 : AppColors.slate900),
                            if (_task.visibility == 'md_private') _detailItem('Visibility', 'MD-Private', AppColors.slate700),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text('Status Actions', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.slate900)),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (canWork && _task.status == 'pending')
                            _actionButton('Start Progress', Icons.play_arrow, AppColors.blue700, () => _updateStatus('in_progress')),
                          if (canWork && _task.status == 'in_progress')
                            _actionButton(
                              'Mark Complete',
                              Icons.check_circle,
                              AppColors.emerald700,
                              _task.isChecklistComplete && openQueries.isEmpty ? () => _updateStatus('completed') : null,
                            ),
                          if (_task.isCompleted && !_task.isVerified && (widget.currentUser.isMD || widget.currentUser.isGM))
                            _actionButton('Verify', Icons.verified_outlined, AppColors.emerald700, _verify),
                          if (_task.isCompleted && (!_task.isVerified || widget.currentUser.isMD || widget.currentUser.isGM))
                            _actionButton('Reopen', Icons.replay, _amber700, () => _updateStatus('in_progress')),
                          if (_task.status != 'completed')
                            _actionButton('Raise Query', Icons.help_outline, _amber700, _showRaiseQueryDialog),
                        ],
                      ),
                      if (!_task.isCompleted && !canWork) ...[
                        const SizedBox(height: 10),
                        Text(
                          'Only the ${_task.department} team can start or complete this task.',
                          style: const TextStyle(fontSize: 12, color: AppColors.slate500),
                        ),
                      ],
                      if (canWork && _task.status == 'in_progress' && openQueries.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        const Text(
                          'Waiting for an answer to the open query below. You can complete this task after that.',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _amber700),
                        ),
                      ],
                      if (canWork && _task.status == 'in_progress' && !_task.isChecklistComplete) ...[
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
                                  'Complete all checklist items (${_task.checklist.where((c) => c.startsWith('[x] ')).length}/${_task.checklist.length}) to unlock Mark Complete',
                                  style: const TextStyle(fontSize: 11, color: _amber700, fontWeight: FontWeight.w500),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (_task.checklist.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Builder(
                          builder: (_) {
                            final total = _task.checklist.length;
                            final done = _task.checklist.where((c) => c.startsWith('[x] ')).length;
                            final allDone = done == total;
                            return Container(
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
                                  ..._task.checklist.asMap().entries.map((entry) {
                                    final i = entry.key;
                                    final item = entry.value;
                                    final checked = item.startsWith('[x] ');
                                    final label = checked ? item.substring(4) : item.startsWith('[ ] ') ? item.substring(4) : item;
                                    return Padding(
                                      padding: EdgeInsets.only(bottom: i == total - 1 ? 0 : 6),
                                      child: InkWell(
                                        onTap: canWork ? () => _toggleChecklistItem(i) : null,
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
                            );
                          },
                        ),
                      ],
                      if (_loadingQueries) ...[
                        const SizedBox(height: 20),
                        const Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                      ] else if (_queries.isNotEmpty) ...[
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
                        ..._queries.map((q) => _queryCard(q)),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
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

  Widget _queryCard(QueryModel query) => QueryCard(
        query: query,
        user: widget.currentUser,
        userGroup: widget.currentUser.executiveGroup,
        onAnswered: () {
          if (mounted) _loadQueries();
          widget.onUpdated();
        },
      );
}
