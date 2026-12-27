import 'package:flutter/material.dart';

import '../../backend/attendance_service.dart';
import '../../backend/department_service.dart';
import '../../backend/employee_service.dart';
import '../../models/attendance_model.dart';
import '../../models/department_model.dart';
import '../../models/employee_model.dart';
import '../../theme/app_theme.dart';

class AttendanceView extends StatefulWidget {
  final EmployeeModel currentUser;
  const AttendanceView({super.key, required this.currentUser});

  @override
  State<AttendanceView> createState() => _AttendanceViewState();
}

class _AttendanceViewState extends State<AttendanceView> {
  final _attendanceService = AttendanceService();
  final _deptService = DepartmentService();
  final _empService = EmployeeService();

  String _tab = 'daily';
  String _deptFilter = 'all';
  DateTime _selectedDate = DateTime.now();
  DateTime _calMonth = DateTime(DateTime.now().year, DateTime.now().month);
  String? _calUserId;

  AttendanceModel? _todayRecord;
  List<AttendanceModel> _dailyRecords = [];
  List<AttendanceModel> _monthlyRecords = [];
  List<DepartmentModel> _departments = [];
  List<EmployeeModel> _employees = [];
  bool _loading = true;
  bool _checkingIn = false;

  bool get _isMdOrGm => widget.currentUser.isMD || widget.currentUser.isGM;

  @override
  void initState() {
    super.initState();
    _calUserId = widget.currentUser.id;
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final results = await Future.wait([
        _attendanceService.getTodayRecord(widget.currentUser.id),
        _attendanceService.getAttendanceForDate(_selectedDate),
        _deptService.getAllDepartments(),
        _empService.getAllEmployees(),
      ]);
      setState(() {
        _todayRecord = results[0] as AttendanceModel?;
        _dailyRecords = results[1] as List<AttendanceModel>;
        _departments = results[2] as List<DepartmentModel>;
        _employees = results[3] as List<EmployeeModel>;
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _loadDailyRecords() async {
    final records = await _attendanceService.getAttendanceForDate(_selectedDate);
    setState(() => _dailyRecords = records);
  }

  Future<void> _loadMonthlyRecords() async {
    final userId = _calUserId ?? widget.currentUser.id;
    final records = await _attendanceService.getUserAttendanceForMonth(userId, _calMonth.year, _calMonth.month);
    setState(() => _monthlyRecords = records);
  }

  Future<void> _doCheckIn() async {
    setState(() => _checkingIn = true);
    try {
      final record = await _attendanceService.checkIn(widget.currentUser.id);
      setState(() {
        _todayRecord = record;
        _checkingIn = false;
      });
      _loadDailyRecords();
    } catch (e) {
      setState(() => _checkingIn = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Check-in failed: $e'), backgroundColor: AppColors.red600, behavior: SnackBarBehavior.floating));
      }
    }
  }

  Future<void> _doCheckOut() async {
    if (_todayRecord == null) return;
    setState(() => _checkingIn = true);
    try {
      await _attendanceService.checkOut(_todayRecord!.id);
      final updated = await _attendanceService.getTodayRecord(widget.currentUser.id);
      setState(() {
        _todayRecord = updated;
        _checkingIn = false;
      });
      _loadDailyRecords();
    } catch (e) {
      setState(() => _checkingIn = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Check-out failed: $e'), backgroundColor: AppColors.red600, behavior: SnackBarBehavior.floating));
      }
    }
  }

  Future<void> _approveRecord(AttendanceModel record) async {
    try {
      await _attendanceService.approveAttendance(record.id, widget.currentUser.id);
      _loadDailyRecords();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Attendance approved'), behavior: SnackBarBehavior.floating));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.red600, behavior: SnackBarBehavior.floating));
      }
    }
  }

  String _fmtTime(DateTime? dt) {
    if (dt == null) return '—';
    final local = dt.toLocal();
    final h = local.hour;
    final m = local.minute.toString().padLeft(2, '0');
    final period = h >= 12 ? 'PM' : 'AM';
    final h12 = h == 0 ? 12 : h > 12 ? h - 12 : h;
    return '$h12:$m $period';
  }

  String _fmtDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  String _deptName(String? deptId) {
    if (deptId == null) return 'Executive Office';
    final match = _departments.where((d) => d.id == deptId);
    return match.isNotEmpty ? match.first.name : deptId;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1440),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header(),
            const SizedBox(height: 24),
            _selfCheckCard(),
            const SizedBox(height: 24),
            _tabBar(),
            const SizedBox(height: 20),
            if (_tab == 'daily') ...[
              if (_isMdOrGm) ...[
                _filterRow(),
                const SizedBox(height: 20),
                _summaryCards(),
                const SizedBox(height: 20),
              ],
              _dailyTable(),
            ] else
              _monthlyCalendar(),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Attendance Management', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.slate900, letterSpacing: -0.3)),
        SizedBox(height: 4),
        Text('Check-in/out, track daily attendance, and monthly overview', style: TextStyle(fontSize: 13, color: AppColors.slate600)),
      ],
    );
  }

  Widget _selfCheckCard() {
    final isCheckedIn = _todayRecord?.isCheckedIn == true;
    final isCompleted = _todayRecord?.isCompleted == true;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isCheckedIn ? AppColors.emerald50 : isCompleted ? AppColors.blue50 : AppColors.slate50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              isCompleted ? Icons.check_circle_outline : isCheckedIn ? Icons.login : Icons.access_time,
              color: isCompleted ? AppColors.blue700 : isCheckedIn ? AppColors.emerald700 : AppColors.slate500,
              size: 22,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isCompleted
                      ? 'Day completed'
                      : isCheckedIn
                          ? 'You are checked in'
                          : 'Not checked in today',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.slate900),
                ),
                const SizedBox(height: 2),
                if (isCompleted)
                  Text(
                    'Check-in: ${_fmtTime(_todayRecord!.checkIn)} · Check-out: ${_fmtTime(_todayRecord!.checkOut)} · Duration: ${_todayRecord!.durationText ?? '—'}',
                    style: const TextStyle(fontSize: 12, color: AppColors.slate500),
                  )
                else if (isCheckedIn)
                  Text(
                    'Checked in at ${_fmtTime(_todayRecord!.checkIn)}',
                    style: const TextStyle(fontSize: 12, color: AppColors.slate500),
                  )
                else
                  const Text('Click Check In to start your attendance for today', style: TextStyle(fontSize: 12, color: AppColors.slate500)),
              ],
            ),
          ),
          if (!isCompleted)
            isCheckedIn
                ? OutlinedButton.icon(
                    onPressed: _checkingIn ? null : _doCheckOut,
                    icon: const Icon(Icons.logout, size: 16),
                    label: Text(_checkingIn ? 'Saving...' : 'Check Out'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.red600,
                      side: const BorderSide(color: AppColors.red200),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  )
                : ElevatedButton.icon(
                    onPressed: _checkingIn ? null : _doCheckIn,
                    icon: const Icon(Icons.login, size: 16),
                    label: Text(_checkingIn ? 'Saving...' : 'Check In'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.emerald700,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                  ),
          if (isCompleted && _todayRecord!.approved)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: AppColors.emerald50, borderRadius: BorderRadius.circular(6), border: Border.all(color: AppColors.emerald200)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.verified, size: 14, color: AppColors.emerald700),
                  const SizedBox(width: 4),
                  const Text('Approved', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.emerald700)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _tabBar() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.slate100, borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.slate200)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _tabButton('daily', 'Daily View', Icons.view_list),
          const SizedBox(width: 4),
          _tabButton('monthly', 'Monthly Calendar', Icons.calendar_month),
        ],
      ),
    );
  }

  Widget _tabButton(String id, String label, IconData icon) {
    final active = _tab == id;
    return InkWell(
      onTap: () {
        setState(() => _tab = id);
        if (id == 'monthly') _loadMonthlyRecords();
      },
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          boxShadow: active ? [BoxShadow(color: Colors.black.withAlpha(13), blurRadius: 2, offset: const Offset(0, 1))] : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: active ? AppColors.slate900 : AppColors.slate500),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(fontSize: 12, fontWeight: active ? FontWeight.w600 : FontWeight.w500, color: active ? AppColors.slate900 : AppColors.slate600)),
          ],
        ),
      ),
    );
  }

  Widget _filterRow() {
    final deptItems = <(String, String)>[
      ('all', 'All Departments'),
      ..._departments.where((d) => d.active).map((d) => (d.id, d.name)),
    ];
    final currentLabel = deptItems.firstWhere((i) => i.$1 == _deptFilter, orElse: () => deptItems.first).$2;

    return Row(
      children: [
        PopupMenuButton<String>(
          onSelected: (v) {
            setState(() => _deptFilter = v);
            _loadDailyRecords();
          },
          offset: const Offset(0, 42),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          elevation: 4,
          itemBuilder: (_) => deptItems.map((item) {
            final selected = item.$1 == _deptFilter;
            return PopupMenuItem<String>(
              value: item.$1,
              height: 40,
              child: Row(
                children: [
                  if (selected) const Icon(Icons.check, size: 14, color: AppColors.blue700) else const SizedBox(width: 14),
                  const SizedBox(width: 8),
                  Expanded(child: Text(item.$2, style: TextStyle(fontSize: 13, fontWeight: selected ? FontWeight.w600 : FontWeight.w400, color: selected ? AppColors.blue700 : AppColors.slate700))),
                ],
              ),
            );
          }).toList(),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6), border: Border.all(color: AppColors.slate300)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.business_outlined, size: 15, color: AppColors.slate500),
                const SizedBox(width: 8),
                Text(currentLabel, style: const TextStyle(fontSize: 13, color: AppColors.slate900)),
                const SizedBox(width: 8),
                const Icon(Icons.unfold_more, size: 16, color: AppColors.slate400),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        InkWell(
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: _selectedDate,
              firstDate: DateTime(2024),
              lastDate: DateTime.now(),
            );
            if (picked != null) {
              setState(() => _selectedDate = picked);
              _loadDailyRecords();
            }
          },
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.slate300)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.calendar_today, size: 14, color: AppColors.slate500),
                const SizedBox(width: 8),
                Text(_fmtDate(_selectedDate), style: const TextStyle(fontSize: 13, fontFamily: 'monospace', color: AppColors.slate700)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _summaryCards() {
    final filtered = _filteredRecords;
    int present = 0, onLeave = 0, halfDay = 0;
    for (final r in filtered) {
      if (r.status == 'present') present++;
      if (r.status == 'on_leave') onLeave++;
      if (r.status == 'half_day') halfDay++;
    }

    final items = [
      ('Present', '$present', AppColors.emerald700, AppColors.emerald50),
      ('On Leave', '$onLeave', const Color(0xFFB45309), const Color(0xFFFFFBEB)),
      ('Half Day', '$halfDay', AppColors.slate800, AppColors.slate50),
    ];

    return Row(
      children: items.map((item) {
        return Expanded(
          child: Container(
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: item.$4, borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.slate200)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.$1, style: const TextStyle(fontSize: 12, color: AppColors.slate600)),
                const SizedBox(height: 6),
                Text(item.$2, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: item.$3)),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  List<AttendanceModel> get _filteredRecords {
    var records = _dailyRecords;
    if (!_isMdOrGm) {
      records = records.where((r) => r.userId == widget.currentUser.id).toList();
    } else if (_deptFilter != 'all') {
      records = records.where((r) => r.userDepartment == _deptFilter).toList();
    }
    return records;
  }

  Widget _dailyTable() {
    final rows = _filteredRecords;

    return Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.slate200)),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _isMdOrGm ? 'Daily Attendance Log' : 'My Attendance',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.slate900),
                ),
                Text('${rows.length} record${rows.length == 1 ? '' : 's'}', style: const TextStyle(fontSize: 12, fontFamily: 'monospace', color: AppColors.slate500)),
              ],
            ),
          ),
          if (rows.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  Icon(Icons.inbox_outlined, size: 36, color: AppColors.slate300),
                  const SizedBox(height: 8),
                  const Text('No attendance records for this date', style: TextStyle(fontSize: 13, color: AppColors.slate500)),
                ],
              ),
            )
          else
            Table(
              border: const TableBorder(top: BorderSide(color: AppColors.slate200), horizontalInside: BorderSide(color: AppColors.slate100)),
              columnWidths: _isMdOrGm
                  ? const {
                      0: FlexColumnWidth(1.0),
                      1: FlexColumnWidth(1.8),
                      2: FlexColumnWidth(1.2),
                      3: FlexColumnWidth(0.8),
                      4: FlexColumnWidth(0.8),
                      5: FlexColumnWidth(0.8),
                      6: FlexColumnWidth(0.7),
                      7: FlexColumnWidth(0.8),
                    }
                  : const {
                      0: FlexColumnWidth(1.0),
                      1: FlexColumnWidth(0.8),
                      2: FlexColumnWidth(0.8),
                      3: FlexColumnWidth(0.8),
                      4: FlexColumnWidth(0.7),
                      5: FlexColumnWidth(0.8),
                    },
              children: [
                TableRow(
                  decoration: const BoxDecoration(color: AppColors.slate50),
                  children: [
                    if (_isMdOrGm) ...[
                      _tCell('Member', header: true),
                      _tCell('Name', header: true),
                      _tCell('Department', header: true),
                    ],
                    _tCell('Status', header: true),
                    _tCell('Check-In', header: true),
                    _tCell('Check-Out', header: true),
                    _tCell('Duration', header: true),
                    if (_isMdOrGm) _tCell('Approval', header: true, center: true),
                    if (!_isMdOrGm) _tCell('Approval', header: true, center: true),
                  ],
                ),
                ...rows.asMap().entries.map((entry) {
                  final r = entry.value;
                  final statusColor = _statusColor(r.status);

                  return TableRow(
                    decoration: BoxDecoration(color: entry.key.isEven ? Colors.white : const Color(0xFFFAFAFA)),
                    children: [
                      if (_isMdOrGm) ...[
                        _tCell(null, child: Text(r.userEmployeeCode ?? '—', style: const TextStyle(fontSize: 12, fontFamily: 'monospace', fontWeight: FontWeight.w600, color: AppColors.slate700))),
                        _tCell(null, child: Text(r.userName ?? '—', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.slate900))),
                        _tCell(null, child: Text(_deptName(r.userDepartment), style: const TextStyle(fontSize: 12, color: AppColors.slate700))),
                      ],
                      _tCell(null, child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: statusColor.$2, borderRadius: BorderRadius.circular(4)),
                        child: Text(_statusLabel(r.status), style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: statusColor.$1)),
                      )),
                      _tCell(null, child: Text(_fmtTime(r.checkIn), style: TextStyle(fontSize: 12, fontFamily: 'monospace', color: r.checkIn != null ? AppColors.emerald700 : AppColors.slate400, fontWeight: r.checkIn != null ? FontWeight.w600 : FontWeight.w400))),
                      _tCell(null, child: Text(_fmtTime(r.checkOut), style: TextStyle(fontSize: 12, fontFamily: 'monospace', color: r.checkOut != null ? AppColors.red600 : AppColors.slate400, fontWeight: r.checkOut != null ? FontWeight.w600 : FontWeight.w400))),
                      _tCell(null, child: Text(r.durationText ?? '—', style: const TextStyle(fontSize: 12, fontFamily: 'monospace', color: AppColors.slate700))),
                      _tCell(null, center: true, child: r.approved
                          ? Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(color: AppColors.emerald50, borderRadius: BorderRadius.circular(4)),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.verified, size: 12, color: AppColors.emerald700),
                                  const SizedBox(width: 3),
                                  const Text('Approved', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.emerald700)),
                                ],
                              ),
                            )
                          : (_isMdOrGm && r.isCompleted)
                              ? SizedBox(
                                  height: 28,
                                  child: OutlinedButton(
                                    onPressed: () => _approveRecord(r),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 10),
                                      textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                                      side: const BorderSide(color: AppColors.blue300),
                                      foregroundColor: AppColors.blue700,
                                    ),
                                    child: const Text('Approve'),
                                  ),
                                )
                              : const Text('Pending', style: TextStyle(fontSize: 11, color: AppColors.slate400)),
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

  Widget _tCell(String? text, {bool header = false, bool center = false, Widget? child}) {
    return TableCell(
      verticalAlignment: TableCellVerticalAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: center
            ? Center(child: child ?? Text(text ?? '', style: TextStyle(fontSize: header ? 12 : 13, fontWeight: header ? FontWeight.w600 : FontWeight.w400, color: header ? AppColors.slate600 : AppColors.slate700)))
            : (child ?? Text(text ?? '', style: TextStyle(fontSize: header ? 12 : 13, fontWeight: header ? FontWeight.w600 : FontWeight.w400, color: header ? AppColors.slate600 : AppColors.slate700))),
      ),
    );
  }

  (Color, Color) _statusColor(String status) {
    switch (status) {
      case 'present': return (AppColors.emerald700, AppColors.emerald50);
      case 'on_leave': return (const Color(0xFFB45309), const Color(0xFFFFFBEB));
      case 'half_day': return (AppColors.slate700, AppColors.slate100);
      default: return (AppColors.red600, AppColors.red50);
    }
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'present': return 'Present';
      case 'on_leave': return 'On Leave';
      case 'half_day': return 'Half Day';
      default: return 'Absent';
    }
  }

  // ── Monthly Calendar ──

  Widget _monthlyCalendar() {
    final empItems = _isMdOrGm
        ? _employees.where((e) => e.isActive).toList()
        : [widget.currentUser];

    final currentEmpLabel = empItems.firstWhere((e) => e.id == _calUserId, orElse: () => empItems.first).fullName;
    final monthNames = ['', 'January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

    final dayMap = <int, AttendanceModel>{};
    for (final r in _monthlyRecords) {
      dayMap[r.date.day] = r;
    }

    final firstWeekday = DateTime(_calMonth.year, _calMonth.month, 1).weekday % 7;
    final daysInMonth = DateTime(_calMonth.year, _calMonth.month + 1, 0).day;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (_isMdOrGm)
              PopupMenuButton<String>(
                onSelected: (v) {
                  setState(() => _calUserId = v);
                  _loadMonthlyRecords();
                },
                offset: const Offset(0, 42),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                elevation: 4,
                itemBuilder: (_) => empItems.map((e) {
                  final selected = e.id == _calUserId;
                  return PopupMenuItem<String>(
                    value: e.id,
                    height: 40,
                    child: Row(
                      children: [
                        if (selected) const Icon(Icons.check, size: 14, color: AppColors.blue700) else const SizedBox(width: 14),
                        const SizedBox(width: 8),
                        Expanded(child: Text(e.fullName, style: TextStyle(fontSize: 13, fontWeight: selected ? FontWeight.w600 : FontWeight.w400, color: selected ? AppColors.blue700 : AppColors.slate700))),
                      ],
                    ),
                  );
                }).toList(),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6), border: Border.all(color: AppColors.slate300)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.person_outline, size: 15, color: AppColors.slate500),
                      const SizedBox(width: 8),
                      Text(currentEmpLabel, style: const TextStyle(fontSize: 13, color: AppColors.slate900)),
                      const SizedBox(width: 8),
                      const Icon(Icons.unfold_more, size: 16, color: AppColors.slate400),
                    ],
                  ),
                ),
              ),
            const SizedBox(width: 16),
            IconButton(
              onPressed: () {
                setState(() => _calMonth = DateTime(_calMonth.year, _calMonth.month - 1));
                _loadMonthlyRecords();
              },
              icon: const Icon(Icons.chevron_left, size: 20),
              style: IconButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
            ),
            Text('${monthNames[_calMonth.month]} ${_calMonth.year}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.slate900)),
            IconButton(
              onPressed: () {
                setState(() => _calMonth = DateTime(_calMonth.year, _calMonth.month + 1));
                _loadMonthlyRecords();
              },
              icon: const Icon(Icons.chevron_right, size: 20),
              style: IconButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.slate200)),
          child: Column(
            children: [
              Row(
                children: ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
                    .map((d) => Expanded(child: Center(child: Text(d, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate500)))))
                    .toList(),
              ),
              const SizedBox(height: 8),
              ..._buildCalendarWeeks(dayMap, firstWeekday, daysInMonth),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _calendarLegend(),
      ],
    );
  }

  List<Widget> _buildCalendarWeeks(Map<int, AttendanceModel> data, int startWeekday, int daysInMonth) {
    final today = DateTime.now();
    final isCurrentMonth = _calMonth.year == today.year && _calMonth.month == today.month;
    final weeks = <Widget>[];

    int day = 1 - startWeekday;
    while (day <= daysInMonth) {
      final cells = <Widget>[];
      for (int i = 0; i < 7; i++) {
        if (day < 1 || day > daysInMonth) {
          cells.add(const Expanded(child: SizedBox(height: 56)));
        } else {
          final record = data[day];
          final isToday = isCurrentMonth && day == today.day;
          Color dotColor = Colors.transparent;
          String? label;
          if (record != null) {
            switch (record.status) {
              case 'present':
                dotColor = AppColors.emerald700;
                label = 'P';
                break;
              case 'on_leave':
                dotColor = const Color(0xFFB45309);
                label = 'L';
                break;
              case 'half_day':
                dotColor = AppColors.slate400;
                label = 'H';
                break;
              default:
                dotColor = AppColors.red600;
                label = 'A';
            }
          }
          cells.add(Expanded(
            child: Container(
              height: 56,
              decoration: isToday ? BoxDecoration(color: AppColors.blue50, borderRadius: BorderRadius.circular(6)) : null,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('$day', style: TextStyle(fontSize: 13, fontWeight: isToday ? FontWeight.w700 : FontWeight.w400, color: isToday ? AppColors.blue700 : AppColors.slate700)),
                  if (label != null) ...[
                    const SizedBox(height: 4),
                    Container(
                      width: 20, height: 20,
                      decoration: BoxDecoration(color: dotColor.withAlpha(30), shape: BoxShape.circle),
                      child: Center(child: Text(label, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: dotColor))),
                    ),
                  ],
                ],
              ),
            ),
          ));
        }
        day++;
      }
      weeks.add(Padding(padding: const EdgeInsets.only(bottom: 4), child: Row(children: cells)));
    }
    return weeks;
  }

  Widget _calendarLegend() {
    final items = [
      ('Present', AppColors.emerald700),
      ('On Leave', const Color(0xFFB45309)),
      ('Half Day', AppColors.slate400),
      ('Absent', AppColors.red600),
    ];
    return Row(
      children: items.map((item) {
        return Padding(
          padding: const EdgeInsets.only(right: 20),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: item.$2, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Text(item.$1, style: const TextStyle(fontSize: 12, color: AppColors.slate600)),
            ],
          ),
        );
      }).toList(),
    );
  }
}
