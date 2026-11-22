import 'package:flutter/material.dart';

import '../../backend/query_service.dart';
import '../../backend/task_service.dart';
import '../../models/employee_model.dart';
import '../../models/task_model.dart';
import '../../theme/app_theme.dart';

class DashboardView extends StatefulWidget {
  final EmployeeModel user;

  const DashboardView({super.key, required this.user});

  @override
  State<DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<DashboardView> {
  final _taskService = TaskService();
  final _queryService = QueryService();

  Map<String, int> _counts = {};
  List<Map<String, dynamic>> _deptStats = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final results = await Future.wait([
        _taskService.getDashboardCounts(widget.user.id),
        _taskService.getDepartmentStats(),
        _queryService.getOpenQueryStatsByDepartment(),
      ]);
      final deptStats = results[1] as List<Map<String, dynamic>>;
      final queryStats = results[2] as Map<String, DeptQueryInfo>;

      for (final stat in deptStats) {
        final dept = stat['department'] as String;
        final qInfo = queryStats[dept];
        if (qInfo != null) {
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
      setState(() => _loading = false);
    }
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
    final personalTasks = _counts['personal_tasks'] ?? 0;
    final clients = _counts['clients'] ?? 0;
    final followUps = _counts['follow_ups'] ?? 0;

    final cards = [
      _CardData('Finance', '$financeCritical', financeCritical == 0 ? 'No critical finance tasks' : '$financeCritical critical priority task${financeCritical == 1 ? '' : 's'}', Icons.account_balance_wallet_outlined, AppColors.emerald700, const Color(0xFFD1FAE5), 'finance_critical'),
      _CardData('Meetings & Appointments', '$meetings', meetings == 0 ? 'No scheduled meetings' : 'Scheduled this week', Icons.event_outlined, AppColors.blue700, const Color(0xFFDBEAFE), 'meetings'),
      _CardData('Personal Tasks', '$personalTasks', personalTasks == 0 ? 'No personal tasks' : '$personalTasks task${personalTasks == 1 ? '' : 's'} assigned', Icons.task_alt_outlined, const Color(0xFFB45309), const Color(0xFFFEF3C7), 'personal_tasks'),
      _CardData('Clients', '$clients', clients == 0 ? 'No client tasks' : 'Active client tasks', Icons.people_outline, AppColors.slate900, AppColors.slate100, 'clients'),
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

  Widget _departmentPerformanceTable() {
    const normalHeaderStyle = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: AppColors.slate600,
    );
    const highlightHeaderStyle = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: AppColors.slate700,
    );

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
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Department Performance Matrix',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: AppColors.slate900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _deptStats.isEmpty && !_loading
                            ? 'No tasks created yet — create your first task above'
                            : 'Live task delivery and dependency tracking across active departments',
                        style: const TextStyle(fontSize: 12, color: AppColors.slate500),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: () {},
                  child: const Text(
                    'View Full Reports',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.blue700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            )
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
            Table(
              border: const TableBorder(
                top: BorderSide(color: AppColors.slate200),
                horizontalInside: BorderSide(color: AppColors.slate100),
              ),
              columnWidths: const {
                0: FlexColumnWidth(1.3),
                1: FlexColumnWidth(1.2),
                2: FlexColumnWidth(0.55),
                3: FlexColumnWidth(0.75),
                4: FlexColumnWidth(0.9),
                5: FlexColumnWidth(1.5),
                6: FlexColumnWidth(1.6),
                7: FlexColumnWidth(0.65),
              },
              children: [
                TableRow(
                  decoration: const BoxDecoration(color: AppColors.slate50),
                  children: [
                    _tableCell(const Text('Department / Role', style: normalHeaderStyle), center: false),
                    _tableCell(const Text('Head / Lead', style: normalHeaderStyle), center: false),
                    _tableCell(const Text('Total', style: normalHeaderStyle), center: true),
                    _tableCell(const Text('Completed', style: normalHeaderStyle), center: true),
                    _tableCell(const Text('Pending', style: highlightHeaderStyle), center: true),
                    _tableCell(const Text('Depends', style: highlightHeaderStyle), center: false),
                    _tableCell(const Text('Reason', style: highlightHeaderStyle), center: false),
                    _tableCell(const Text('Overdue', style: normalHeaderStyle), center: true),
                  ],
                ),
                ..._deptStats.asMap().entries.map((entry) {
                  final i = entry.key;
                  final r = entry.value;
                  final isExec = r['isExecutive'] == true;
                  final isEven = i.isEven;
                  final rowBg = isExec
                      ? const Color(0xFFF0F4FF)
                      : isEven
                          ? Colors.white
                          : const Color(0xFFFAFAFA);
                  final total = r['total'] as int;
                  final completed = r['completed'] as int;
                  final pending = r['pending'] as int;
                  final overdue = r['overdue'] as int;
                  final depends = r['depends'] as String;
                  final reason = r['depend_reason'] as String;
                  final hasDep = depends != '—';

                  return TableRow(
                    decoration: BoxDecoration(color: rowBg),
                    children: [
                      _tableCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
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
                                r['department'] as String,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: isExec ? FontWeight.w700 : FontWeight.w600,
                                  color: isExec ? AppColors.blue800 : AppColors.slate900,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      _tableCell(
                        Text(r['hod'] as String, style: TextStyle(fontSize: 13, color: isExec ? AppColors.blue700 : AppColors.slate700, fontWeight: isExec ? FontWeight.w600 : FontWeight.w400)),
                      ),
                      _tableCell(
                        Text('$total', style: const TextStyle(fontSize: 13, fontFamily: 'monospace', color: AppColors.slate700)),
                        center: true,
                      ),
                      _tableCell(
                        Text('$completed', style: const TextStyle(fontSize: 13, fontFamily: 'monospace', fontWeight: FontWeight.w600, color: AppColors.emerald700)),
                        center: true,
                      ),
                      _tableCell(
                        Text(
                          '$pending',
                          style: TextStyle(
                            fontSize: 13,
                            fontFamily: 'monospace',
                            fontWeight: pending > 0 ? FontWeight.w700 : FontWeight.w400,
                            color: pending > 0 ? const Color(0xFF92400E) : AppColors.slate400,
                          ),
                        ),
                        center: true,
                      ),
                      _tableCell(
                        hasDep
                            ? _dependsChip(depends)
                            : const Text('—', style: TextStyle(fontSize: 12, color: AppColors.slate400)),
                      ),
                      _tableCell(
                        Text(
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
                      _tableCell(
                        overdue > 0
                            ? Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.red50,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: AppColors.red200),
                                ),
                                child: Text(
                                  '$overdue',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontFamily: 'monospace',
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.red600,
                                  ),
                                ),
                              )
                            : const Text('—', style: TextStyle(fontSize: 12, color: AppColors.slate400)),
                        center: true,
                      ),
                    ],
                  );
                }),
              ],
            ),
        ],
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

  Widget _tableCell(Widget child, {bool center = false}) {
    return TableCell(
      verticalAlignment: TableCellVerticalAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: center ? Center(child: child) : child,
      ),
    );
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
  List<TaskModel> _tasks = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadTasks();
  }

  Future<void> _loadTasks() async {
    try {
      final tasks = await widget.taskService.getTasksForCard(widget.cardType, widget.userId);
      setState(() {
        _tasks = tasks;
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
                      0: FlexColumnWidth(0.8),
                      1: FlexColumnWidth(2.2),
                      2: FlexColumnWidth(1.2),
                      3: FlexColumnWidth(1.0),
                      4: FlexColumnWidth(0.8),
                      5: FlexColumnWidth(0.8),
                    },
                    children: [
                      TableRow(
                        decoration: const BoxDecoration(
                          color: AppColors.slate50,
                          borderRadius: BorderRadius.only(topLeft: Radius.circular(8), topRight: Radius.circular(8)),
                        ),
                        children: [
                          _headerCell('Task Code'),
                          _headerCell('Title'),
                          _headerCell('Assigned To'),
                          _headerCell('Department'),
                          _headerCell('Status'),
                          _headerCell('Due Date'),
                        ],
                      ),
                      ..._tasks.asMap().entries.map((entry) {
                        final i = entry.key;
                        final task = entry.value;
                        final sColor = _statusColor(task);
                        final rowBg = i.isEven ? Colors.white : const Color(0xFFFAFAFA);

                        return TableRow(
                          decoration: BoxDecoration(color: rowBg),
                          children: [
                            _dataCell(
                              Text(task.taskCode, style: const TextStyle(fontSize: 12, fontFamily: 'monospace', fontWeight: FontWeight.w600, color: AppColors.slate700)),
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
                              Text(task.assignedToName ?? '—', style: const TextStyle(fontSize: 12, color: AppColors.slate700)),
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
                              Text(
                                _fmtDate(task.dueDate),
                                style: TextStyle(fontSize: 12, fontFamily: 'monospace', color: task.isOverdue ? AppColors.red600 : AppColors.slate700, fontWeight: task.isOverdue ? FontWeight.w700 : FontWeight.w400),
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
