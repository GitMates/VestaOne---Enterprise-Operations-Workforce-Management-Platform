import 'package:flutter/material.dart';

import '../../backend/department_service.dart';
import '../../models/department_model.dart';
import '../../theme/app_theme.dart';

class RRView extends StatefulWidget {
  const RRView({super.key});

  @override
  State<RRView> createState() => _RRViewState();
}

class _RRViewState extends State<RRView> {
  String _subView = 'responsibilities';
  String _deptFilter = 'all';
  String _freqFilter = 'all';
  String _statusFilter = 'all';

  final _deptService = DepartmentService();
  List<DepartmentModel> _dbDepartments = [];

  List<(String, String)> get _deptFilterItems {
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

  static const _responsibilities = [
    _Responsibility('Daily Production Log Review', 'Ramesh Kumar', 'Production', 'Daily', 5, 'Active'),
    _Responsibility('Quality Inspection Checklist', 'Priya Sharma', 'Quality Control', 'Daily', 4, 'Active'),
    _Responsibility('Weekly Logistics Report', 'Arun Prakash', 'Logistics', 'Weekly', 6, 'Active'),
    _Responsibility('Equipment Maintenance Schedule', 'Suresh Babu', 'Maintenance', 'Weekly', 8, 'Active'),
    _Responsibility('Monthly HR Compliance Review', 'Lakshmi Devi', 'HR & Admin', 'Monthly', 10, 'Active'),
    _Responsibility('Financial Reconciliation Checklist', 'Karthik Rajan', 'Finance', 'Monthly', 7, 'Active'),
  ];

  static const _templates = [
    _Template('Daily Operations Log', 'Standard daily operational log review for production and quality teams', 'Production', 'Daily', 5),
    _Template('Weekly Safety Inspection', 'Comprehensive safety and compliance inspection across all departments', 'Maintenance', 'Weekly', 8),
    _Template('Monthly Compliance Audit', 'End-of-month regulatory compliance and documentation audit', 'HR & Admin', 'Monthly', 12),
    _Template('Quality Control Verification', 'Standard QC verification checklist for incoming and outgoing materials', 'Quality Control', 'Daily', 6),
  ];

  static const _complianceRows = [
    _ComplianceRow('Ramesh Kumar', 'Production', 'Daily Production Log', 'Nov 21, 2026', 4, 5, 80, 'In Progress'),
    _ComplianceRow('Priya Sharma', 'Quality Control', 'Quality Inspection', 'Nov 21, 2026', 4, 4, 100, 'Completed'),
    _ComplianceRow('Arun Prakash', 'Logistics', 'Weekly Logistics Report', 'Nov 18-24', 3, 6, 50, 'In Progress'),
    _ComplianceRow('Suresh Babu', 'Maintenance', 'Equipment Maintenance', 'Nov 18-24', 7, 8, 88, 'In Progress'),
    _ComplianceRow('Lakshmi Devi', 'HR & Admin', 'HR Compliance Review', 'Nov 2026', 8, 10, 80, 'In Progress'),
    _ComplianceRow('Karthik Rajan', 'Finance', 'Financial Reconciliation', 'Nov 2026', 5, 7, 71, 'In Progress'),
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(),
          const SizedBox(height: 24),
          _buildTabs(),
          const SizedBox(height: 20),
          _buildFilters(),
          const SizedBox(height: 20),
          if (_subView == 'responsibilities') _buildResponsibilitiesTable(),
          if (_subView == 'templates') _buildTemplatesGrid(),
          if (_subView == 'monitoring') ...[
            _buildComplianceSummary(),
            const SizedBox(height: 20),
            _buildComplianceTable(),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Roles & Responsibilities Management',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.slate900,
                  letterSpacing: -0.3,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Define, assign, and monitor recurring operational checklists',
                style: TextStyle(fontSize: 13, color: AppColors.slate600),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        ElevatedButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.add, size: 16),
          label: const Text('Assign R&R'),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _buildTabs() {
    final tabs = [
      ('responsibilities', 'Responsibilities'),
      ('templates', 'Templates'),
      ('monitoring', 'Compliance Monitoring'),
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.slate100,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: tabs.map((tab) {
          final active = _subView == tab.$1;
          return Padding(
            padding: const EdgeInsets.only(right: 2),
            child: InkWell(
              onTap: () => setState(() => _subView = tab.$1),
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
                child: Text(
                  tab.$2,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                    color: active ? AppColors.slate900 : AppColors.slate600,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildFilters() {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [
        _filterDropdown(
          value: _deptFilter,
          items: _deptFilterItems,
          onChanged: (v) => setState(() => _deptFilter = v),
        ),
        _filterDropdown(
          value: _freqFilter,
          items: const [
            ('all', 'All Frequencies'),
            ('daily', 'Daily'),
            ('weekly', 'Weekly'),
            ('monthly', 'Monthly'),
          ],
          onChanged: (v) => setState(() => _freqFilter = v),
        ),
        _filterDropdown(
          value: _statusFilter,
          items: const [
            ('all', 'All Statuses'),
            ('active', 'Active'),
            ('completed', 'Completed'),
            ('paused', 'Paused'),
          ],
          onChanged: (v) => setState(() => _statusFilter = v),
        ),
      ],
    );
  }

  Widget _filterDropdown({
    required String value,
    required List<(String, String)> items,
    required ValueChanged<String> onChanged,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.slate300),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isDense: true,
          style: const TextStyle(fontSize: 13, color: AppColors.slate700),
          items: items
              .map((i) => DropdownMenuItem(value: i.$1, child: Text(i.$2)))
              .toList(),
          onChanged: (v) => onChanged(v ?? value),
        ),
      ),
    );
  }

  // ── Responsibilities Tab ──────────────────────────────────

  Widget _buildResponsibilitiesTable() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Active Responsibilities',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.slate900),
                ),
                Text(
                  '${_responsibilities.length} assigned',
                  style: const TextStyle(fontSize: 12, fontFamily: 'monospace', color: AppColors.slate500),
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
              headingTextStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate600),
              dataTextStyle: const TextStyle(fontSize: 13, color: AppColors.slate700),
              columns: const [
                DataColumn(label: Text('Title')),
                DataColumn(label: Text('Assigned To')),
                DataColumn(label: Text('Department')),
                DataColumn(label: Text('Frequency')),
                DataColumn(label: Text('Items'), numeric: true),
                DataColumn(label: Text('Status')),
              ],
              rows: _responsibilities.map((r) {
                return DataRow(cells: [
                  DataCell(Text(r.title, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.slate900))),
                  DataCell(Text(r.employee)),
                  DataCell(Text(r.department)),
                  DataCell(_freqBadge(r.frequency)),
                  DataCell(Text('${r.itemCount}', style: const TextStyle(fontFamily: 'monospace'))),
                  DataCell(_statusBadge(r.status)),
                ]);
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  // ── Templates Tab ─────────────────────────────────────────

  Widget _buildTemplatesGrid() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 800 ? 2 : 1;
        final w = (constraints.maxWidth - (cols - 1) * 16) / cols;
        return Wrap(
          spacing: 16,
          runSpacing: 16,
          children: _templates.map((t) {
            return SizedBox(
              width: w,
              child: _templateCard(t),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _templateCard(_Template t) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  t.title,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.slate900),
                ),
              ),
              _freqBadge(t.frequency),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            t.description,
            style: const TextStyle(fontSize: 13, color: AppColors.slate600, height: 1.4),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _infoChip(Icons.business_outlined, t.department),
              const SizedBox(width: 12),
              _infoChip(Icons.checklist, '${t.itemCount} items'),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.add, size: 14),
                label: const Text('Assign'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.edit_outlined, size: 14),
                label: const Text('Edit'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoChip(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: AppColors.slate500),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 12, color: AppColors.slate600)),
      ],
    );
  }

  // ── Compliance Monitoring Tab ─────────────────────────────

  Widget _buildComplianceSummary() {
    final cards = [
      ('Total Checklists', '18', null),
      ('Completed', '8', 'success'),
      ('Pending', '10', 'warning'),
      ('Compliance Rate', '76%', null),
    ];

    return Row(
      children: cards.map((c) {
        Color valColor;
        switch (c.$3) {
          case 'success':
            valColor = AppColors.emerald700;
            break;
          case 'warning':
            valColor = const Color(0xFFB45309);
            break;
          default:
            valColor = AppColors.slate900;
        }
        return Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 6),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppColors.slate200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.$1, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.slate600)),
                const SizedBox(height: 6),
                Text(c.$2, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: valColor)),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildComplianceTable() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Checklist Completion Tracker',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.slate900),
                ),
                Text(
                  'Current Period',
                  style: TextStyle(fontSize: 12, color: AppColors.slate500),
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
              columnSpacing: 24,
              horizontalMargin: 20,
              headingTextStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate600),
              dataTextStyle: const TextStyle(fontSize: 13, color: AppColors.slate700),
              columns: const [
                DataColumn(label: Text('Assigned To')),
                DataColumn(label: Text('Department')),
                DataColumn(label: Text('Checklist')),
                DataColumn(label: Text('Period')),
                DataColumn(label: Text('Progress'), numeric: true),
                DataColumn(label: Text('Compliance'), numeric: true),
                DataColumn(label: Text('Status')),
              ],
              rows: _complianceRows.map((r) {
                return DataRow(cells: [
                  DataCell(Text(r.employee, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.slate900))),
                  DataCell(Text(r.department)),
                  DataCell(Text(r.checklist)),
                  DataCell(Text(r.period, style: const TextStyle(fontFamily: 'monospace', fontSize: 12))),
                  DataCell(Text('${r.done}/${r.total}', style: const TextStyle(fontFamily: 'monospace'))),
                  DataCell(Text(
                    '${r.compliancePct}%',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.w600,
                      color: r.compliancePct >= 80 ? AppColors.emerald700 : const Color(0xFFB45309),
                    ),
                  )),
                  DataCell(_statusBadge(r.status)),
                ]);
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  // ── Shared Badges ─────────────────────────────────────────

  Widget _freqBadge(String freq) {
    Color bg;
    Color fg;
    switch (freq) {
      case 'Daily':
        bg = AppColors.blue50;
        fg = AppColors.blue700;
        break;
      case 'Weekly':
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFB45309);
        break;
      case 'Monthly':
        bg = AppColors.emerald50;
        fg = AppColors.emerald700;
        break;
      default:
        bg = AppColors.slate100;
        fg = AppColors.slate600;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        freq,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }

  Widget _statusBadge(String status) {
    Color bg;
    Color fg;
    switch (status) {
      case 'Active':
      case 'Completed':
        bg = AppColors.emerald50;
        fg = AppColors.emerald700;
        break;
      case 'In Progress':
        bg = AppColors.blue50;
        fg = AppColors.blue700;
        break;
      case 'Paused':
        bg = AppColors.slate100;
        fg = AppColors.slate600;
        break;
      default:
        bg = AppColors.slate100;
        fg = AppColors.slate600;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        status,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }
}

class _Responsibility {
  final String title;
  final String employee;
  final String department;
  final String frequency;
  final int itemCount;
  final String status;

  const _Responsibility(this.title, this.employee, this.department, this.frequency, this.itemCount, this.status);
}

class _Template {
  final String title;
  final String description;
  final String department;
  final String frequency;
  final int itemCount;

  const _Template(this.title, this.description, this.department, this.frequency, this.itemCount);
}

class _ComplianceRow {
  final String employee;
  final String department;
  final String checklist;
  final String period;
  final int done;
  final int total;
  final int compliancePct;
  final String status;

  const _ComplianceRow(this.employee, this.department, this.checklist, this.period, this.done, this.total, this.compliancePct, this.status);
}
