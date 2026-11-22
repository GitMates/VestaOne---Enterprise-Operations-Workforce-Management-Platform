import 'package:flutter/material.dart';

import '../../backend/department_service.dart';
import '../../models/department_model.dart';
import '../../theme/app_theme.dart';

class AttendanceView extends StatefulWidget {
  const AttendanceView({super.key});

  @override
  State<AttendanceView> createState() => _AttendanceViewState();
}

class _AttendanceViewState extends State<AttendanceView> {
  String _tab = 'daily';
  String _deptFilter = 'all';
  bool _checkedIn = false;
  String? _checkInTime;
  String _calendarEmployee = 'VST-003';

  final _deptService = DepartmentService();
  List<DepartmentModel> _dbDepartments = [];

  List<(String, String)> get _departments {
    return [
      ('all', 'All Departments'),
      ..._dbDepartments.map((d) => (d.code.toLowerCase(), d.name)),
    ];
  }

  @override
  void initState() {
    super.initState();
    _loadDepartments();
  }

  Future<void> _loadDepartments() async {
    try {
      final depts = await _deptService.getActiveDepartments();
      setState(() => _dbDepartments = depts);
    } catch (_) {}
  }

  static const _employees = [
    _AttendanceRow('VST-003', 'Ramesh Kumar', 'Production', 'Present', '08:15 AM', '06:12 PM', '9h 57m'),
    _AttendanceRow('VST-004', 'Priya Sharma', 'Quality Control', 'Present', '08:30 AM', '06:00 PM', '9h 30m'),
    _AttendanceRow('VST-005', 'Arun Prakash', 'Logistics', 'Present', '08:45 AM', '06:30 PM', '9h 45m'),
    _AttendanceRow('VST-006', 'Suresh Babu', 'Maintenance', 'Present', '08:00 AM', '05:45 PM', '9h 45m'),
    _AttendanceRow('VST-007', 'Lakshmi Devi', 'HR & Admin', 'Present', '09:00 AM', '06:15 PM', '9h 15m'),
    _AttendanceRow('VST-008', 'Karthik Rajan', 'Finance', 'On Leave', '—', '—', '—'),
    _AttendanceRow('VST-009', 'Meena Sundari', 'Production', 'Half Day', '08:20 AM', '01:00 PM', '4h 40m'),
    _AttendanceRow('VST-010', 'Vijay Kumar', 'Logistics', 'On Leave', '—', '—', '—'),
  ];

  List<_AttendanceRow> get _filteredEmployees {
    if (_deptFilter == 'all') return _employees;
    return _employees
        .where((e) => e.department.toLowerCase().contains(
            _deptFilter == 'qc' ? 'quality' : _deptFilter))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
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
              _filterRow(),
              const SizedBox(height: 20),
              _summaryCards(),
              const SizedBox(height: 20),
              _dailyTable(),
            ] else
              _monthlyCalendar(),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Attendance Management',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AppColors.slate900,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'IST-synchronized attendance tracking, check-in/out, and monthly overview',
          style: TextStyle(fontSize: 13, color: AppColors.slate600),
        ),
      ],
    );
  }

  Widget _selfCheckCard() {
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
              color: _checkedIn ? AppColors.emerald50 : AppColors.blue50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              _checkedIn ? Icons.login : Icons.access_time,
              color: _checkedIn ? AppColors.emerald700 : AppColors.blue700,
              size: 22,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _checkedIn ? 'You are checked in' : 'Not checked in today',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.slate900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  _checkedIn
                      ? 'Checked in at $_checkInTime · Duration running'
                      : 'Click Check In to start your attendance for today',
                  style: const TextStyle(fontSize: 12, color: AppColors.slate500),
                ),
              ],
            ),
          ),
          if (!_checkedIn)
            ElevatedButton.icon(
              onPressed: () {
                final now = TimeOfDay.now();
                setState(() {
                  _checkedIn = true;
                  _checkInTime =
                      '${now.hourOfPeriod == 0 ? 12 : now.hourOfPeriod}:${now.minute.toString().padLeft(2, '0')} ${now.period == DayPeriod.am ? 'AM' : 'PM'}';
                });
              },
              icon: const Icon(Icons.login, size: 16),
              label: const Text('Check In'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.emerald700,
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            )
          else
            OutlinedButton.icon(
              onPressed: () => setState(() => _checkedIn = false),
              icon: const Icon(Icons.logout, size: 16),
              label: const Text('Check Out'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.red600,
                side: const BorderSide(color: AppColors.red200),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
    );
  }

  Widget _tabBar() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.slate100,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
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
      onTap: () => setState(() => _tab = id),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          boxShadow: active
              ? [BoxShadow(color: Colors.black.withAlpha(13), blurRadius: 2, offset: const Offset(0, 1))]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: active ? AppColors.slate900 : AppColors.slate500),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                color: active ? AppColors.slate900 : AppColors.slate600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterRow() {
    return Row(
      children: [
        SizedBox(
          width: 160,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.slate300),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _deptFilter,
                isExpanded: true,
                style: const TextStyle(fontSize: 13, color: AppColors.slate700),
                items: _departments
                    .map((d) => DropdownMenuItem(value: d.$1, child: Text(d.$2)))
                    .toList(),
                onChanged: (v) => setState(() => _deptFilter = v ?? 'all'),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.slate300),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.calendar_today, size: 14, color: AppColors.slate500),
              const SizedBox(width: 8),
              Text(
                '21 Nov 2026',
                style: const TextStyle(
                  fontSize: 13,
                  fontFamily: 'monospace',
                  color: AppColors.slate700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _summaryCards() {
    final items = [
      ('Present', '21', AppColors.emerald700, AppColors.emerald50),
      ('On Leave', '2', const Color(0xFFB45309), const Color(0xFFFFFBEB)),
      ('Half Day', '1', AppColors.slate800, AppColors.slate50),
      ('Absent', '0', AppColors.slate500, AppColors.slate50),
    ];

    return Row(
      children: items.map((item) {
        return Expanded(
          child: Container(
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: item.$4,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.slate200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.$1,
                  style: const TextStyle(fontSize: 12, color: AppColors.slate600),
                ),
                const SizedBox(height: 6),
                Text(
                  item.$2,
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'monospace',
                    color: item.$3,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _dailyTable() {
    final rows = _filteredEmployees;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Daily Attendance Log',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.slate900,
                  ),
                ),
                Text(
                  '${rows.length} members',
                  style: const TextStyle(
                    fontSize: 12,
                    fontFamily: 'monospace',
                    color: AppColors.slate500,
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.slate200),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 44,
              dataRowMinHeight: 48,
              dataRowMaxHeight: 48,
              columnSpacing: 28,
              horizontalMargin: 20,
              headingTextStyle: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.slate600,
              ),
              dataTextStyle: const TextStyle(fontSize: 13, color: AppColors.slate700),
              columns: const [
                DataColumn(label: Text('Member ID')),
                DataColumn(label: Text('Name')),
                DataColumn(label: Text('Department')),
                DataColumn(label: Text('Status')),
                DataColumn(label: Text('Check-In')),
                DataColumn(label: Text('Check-Out')),
                DataColumn(label: Text('Duration')),
              ],
              rows: rows.map((r) {
                Color badgeColor;
                Color badgeBg;
                switch (r.status) {
                  case 'Present':
                    badgeColor = AppColors.emerald700;
                    badgeBg = AppColors.emerald50;
                    break;
                  case 'On Leave':
                    badgeColor = const Color(0xFFB45309);
                    badgeBg = const Color(0xFFFFFBEB);
                    break;
                  case 'Half Day':
                    badgeColor = AppColors.slate700;
                    badgeBg = AppColors.slate100;
                    break;
                  default:
                    badgeColor = AppColors.red600;
                    badgeBg = AppColors.red50;
                }

                return DataRow(cells: [
                  DataCell(Text(
                    r.id,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12, fontWeight: FontWeight.w600),
                  )),
                  DataCell(Text(
                    r.name,
                    style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.slate900),
                  )),
                  DataCell(Text(r.department)),
                  DataCell(Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      r.status,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: badgeColor,
                      ),
                    ),
                  )),
                  DataCell(Text(
                    r.checkIn,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  )),
                  DataCell(Text(
                    r.checkOut,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  )),
                  DataCell(Text(
                    r.duration,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  )),
                ]);
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _monthlyCalendar() {
    final empNames = [
      ('VST-003', 'Ramesh Kumar'),
      ('VST-004', 'Priya Sharma'),
      ('VST-005', 'Arun Prakash'),
      ('VST-006', 'Suresh Babu'),
      ('VST-007', 'Lakshmi Devi'),
      ('VST-008', 'Karthik Rajan'),
    ];

    // Static calendar data: day -> status
    final Map<int, String> calendarData = {
      1: 'present', 2: 'present', 3: 'present', 4: 'present', 5: 'present',
      6: 'leave', 7: 'leave',
      8: 'present', 9: 'present', 10: 'half', 11: 'present', 12: 'present',
      13: 'leave', 14: 'leave',
      15: 'present', 16: 'present', 17: 'present', 18: 'present', 19: 'present',
      20: 'leave', 21: 'present',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SizedBox(
              width: 220,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.slate300),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _calendarEmployee,
                    isExpanded: true,
                    style: const TextStyle(fontSize: 13, color: AppColors.slate700),
                    items: empNames
                        .map((e) => DropdownMenuItem(value: e.$1, child: Text(e.$2)))
                        .toList(),
                    onChanged: (v) => setState(() => _calendarEmployee = v ?? 'VST-003'),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            const Text(
              'November 2026',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.slate900,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.slate200),
          ),
          child: Column(
            children: [
              Row(
                children: ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
                    .map((d) => Expanded(
                          child: Center(
                            child: Text(
                              d,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.slate500,
                              ),
                            ),
                          ),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 8),
              // Nov 2026 starts on Sunday (day 0)
              ..._buildCalendarWeeks(calendarData),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _calendarLegend(),
      ],
    );
  }

  List<Widget> _buildCalendarWeeks(Map<int, String> data) {
    // Nov 2026 starts on Sunday, 30 days
    const startWeekday = 0; // Sunday = 0
    const daysInMonth = 30;
    final weeks = <Widget>[];

    int day = 1 - startWeekday;
    while (day <= daysInMonth) {
      final cells = <Widget>[];
      for (int i = 0; i < 7; i++) {
        if (day < 1 || day > daysInMonth) {
          cells.add(const Expanded(child: SizedBox(height: 48)));
        } else {
          final status = data[day];
          Color dotColor;
          switch (status) {
            case 'present':
              dotColor = AppColors.emerald700;
              break;
            case 'leave':
              dotColor = const Color(0xFFB45309);
              break;
            case 'half':
              dotColor = AppColors.slate400;
              break;
            case 'absent':
              dotColor = AppColors.red600;
              break;
            default:
              dotColor = Colors.transparent;
          }
          cells.add(Expanded(
            child: Container(
              height: 48,
              alignment: Alignment.center,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '$day',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: day == 21 ? FontWeight.w700 : FontWeight.w400,
                      color: day == 21 ? AppColors.blue700 : AppColors.slate700,
                    ),
                  ),
                  if (status != null) ...[
                    const SizedBox(height: 4),
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ));
        }
        day++;
      }
      weeks.add(Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: cells),
      ));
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
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: item.$2,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                item.$1,
                style: const TextStyle(fontSize: 12, color: AppColors.slate600),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

class _AttendanceRow {
  final String id;
  final String name;
  final String department;
  final String status;
  final String checkIn;
  final String checkOut;
  final String duration;

  const _AttendanceRow(this.id, this.name, this.department, this.status,
      this.checkIn, this.checkOut, this.duration);
}
