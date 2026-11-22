import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../backend/department_service.dart';
import '../../backend/employee_service.dart';
import '../../models/department_model.dart';
import '../../models/employee_model.dart';
import '../../theme/app_theme.dart';

class DepartmentsView extends StatefulWidget {
  const DepartmentsView({super.key});

  @override
  State<DepartmentsView> createState() => _DepartmentsViewState();
}

class _DepartmentsViewState extends State<DepartmentsView>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtl;
  String _search = '';
  String _deptFilter = 'all';

  final _deptService = DepartmentService();
  final _empService = EmployeeService();

  List<DepartmentModel> _departments = [];
  List<EmployeeModel> _employees = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _tabCtl = TabController(length: 3, vsync: this);
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final results = await Future.wait([
        _deptService.getAllDepartments(),
        _empService.getAllEmployees(),
      ]);
      setState(() {
        _departments = results[0] as List<DepartmentModel>;
        _employees = results[1] as List<EmployeeModel>;
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  String _hodName(DepartmentModel dept) {
    if (dept.headEmployeeId == null) return '—';
    final match = _employees.where((e) => e.id == dept.headEmployeeId);
    return match.isNotEmpty ? match.first.fullName : '—';
  }

  int _empCount(DepartmentModel dept) {
    return _employees.where((e) => e.departmentId == dept.id && e.isActive).length;
  }

  Future<void> _showAddDepartmentDialog() async {
    final nameCtl = TextEditingController();
    final codeCtl = TextEditingController();
    final descCtl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<DepartmentModel>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        child: Container(
          width: 420,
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
                      decoration: BoxDecoration(color: AppColors.blue50, borderRadius: BorderRadius.circular(8)),
                      child: const Icon(Icons.add_business, size: 18, color: AppColors.blue700),
                    ),
                    const SizedBox(width: 10),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Add Department', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.slate900)),
                        Text('Create a new organizational department', style: TextStyle(fontSize: 11, color: AppColors.slate500)),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text('Department Name', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: nameCtl,
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                  style: const TextStyle(fontSize: 13),
                  decoration: const InputDecoration(hintText: 'e.g. Operations', contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                ),
                const SizedBox(height: 14),
                const Text('Code', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: codeCtl,
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [LengthLimitingTextInputFormatter(10)],
                  style: const TextStyle(fontSize: 13, fontFamily: 'monospace'),
                  decoration: const InputDecoration(hintText: 'e.g. OPS', contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
                ),
                const SizedBox(height: 14),
                const Text('Description', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: descCtl,
                  maxLines: 2,
                  style: const TextStyle(fontSize: 13),
                  decoration: const InputDecoration(hintText: 'Brief department description...', contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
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
                          try {
                            final dept = await _deptService.createDepartment(
                              code: codeCtl.text.trim().toUpperCase(),
                              name: nameCtl.text.trim(),
                              description: descCtl.text.trim(),
                            );
                            if (ctx.mounted) Navigator.of(ctx).pop(dept);
                          } catch (e) {
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                                content: Text('Failed: $e'),
                                backgroundColor: AppColors.red600,
                                behavior: SnackBarBehavior.floating,
                              ));
                            }
                          }
                        },
                        icon: const Icon(Icons.add, size: 14),
                        label: const Text('Create'),
                        style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 16), textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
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

    if (result != null) {
      setState(() => _departments.add(result));
    }
  }

  @override
  void dispose() {
    _tabCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _header(),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
              : TabBarView(
                  controller: _tabCtl,
                  children: [
                    _departmentsTab(),
                    _employeesTab(),
                    _hierarchyTab(),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _header() {
    return Container(
      color: AppColors.slate50,
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Organization & Department Management',
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: AppColors.slate900, letterSpacing: -0.3),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Manage departments, members, and organizational hierarchy',
                      style: TextStyle(fontSize: 13, color: AppColors.slate600),
                    ),
                  ],
                ),
              ),
              ElevatedButton.icon(
                onPressed: _showAddDepartmentDialog,
                icon: const Icon(Icons.add, size: 16),
                label: const Text('Add Department'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          TabBar(
            controller: _tabCtl,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: AppColors.slate900,
            unselectedLabelColor: AppColors.slate500,
            labelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            unselectedLabelStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            indicatorColor: AppColors.blue700,
            indicatorWeight: 2,
            tabs: const [
              Tab(text: 'Departments'),
              Tab(text: 'Members'),
              Tab(text: 'Org Hierarchy'),
            ],
          ),
        ],
      ),
    );
  }

  // ── Departments Tab ────────────────────────────────────

  Widget _departmentsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cols = constraints.maxWidth >= 900 ? 3 : constraints.maxWidth >= 560 ? 2 : 1;
          const spacing = 16.0;
          final cardWidth = (constraints.maxWidth - (cols - 1) * spacing) / cols;

          if (_departments.isEmpty) {
            return _emptyState('No departments yet', 'Click "Add Department" to create your first department');
          }

          return Wrap(
            spacing: spacing,
            runSpacing: spacing,
            children: _departments.map((d) => SizedBox(
              width: cardWidth,
              child: _deptCard(d),
            )).toList(),
          );
        },
      ),
    );
  }

  Widget _deptCard(DepartmentModel dept) {
    final hod = _hodName(dept);
    final count = _empCount(dept);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: dept.active ? AppColors.slate200 : AppColors.red200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  dept.name,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.slate900),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!dept.active)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      margin: const EdgeInsets.only(right: 6),
                      decoration: BoxDecoration(color: AppColors.red50, borderRadius: BorderRadius.circular(4)),
                      child: const Text('Inactive', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.red600)),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: AppColors.slate100, borderRadius: BorderRadius.circular(4)),
                    child: Text(
                      dept.code,
                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, fontFamily: 'monospace', color: AppColors.slate600),
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (dept.description.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              dept.description,
              style: const TextStyle(fontSize: 12, color: AppColors.slate500),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.person, size: 14, color: AppColors.slate400),
              const SizedBox(width: 6),
              Text(hod, style: const TextStyle(fontSize: 13, color: AppColors.slate700)),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.people_outline, size: 14, color: AppColors.slate400),
              const SizedBox(width: 6),
              Text('$count member${count == 1 ? '' : 's'}', style: const TextStyle(fontSize: 13, color: AppColors.slate600)),
            ],
          ),
        ],
      ),
    );
  }

  // ── Employees Tab ──────────────────────────────────────

  Widget _employeesTab() {
    final filtered = _employees.where((e) {
      if (_deptFilter != 'all' && (e.departmentId ?? 'exec') != _deptFilter) return false;
      if (_search.isNotEmpty) {
        final q = _search.toLowerCase();
        return e.fullName.toLowerCase().contains(q) ||
            e.employeeCode.toLowerCase().contains(q) ||
            (e.designation ?? '').toLowerCase().contains(q);
      }
      return true;
    }).toList();

    final deptFilterItems = <_FilterItem>[
      const _FilterItem('all', 'All Departments'),
      const _FilterItem('exec', 'Executive Office'),
      ..._departments.map((d) => _FilterItem(d.id, d.name)),
    ];

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: TextField(
                  onChanged: (v) => setState(() => _search = v),
                  decoration: InputDecoration(
                    hintText: 'Search by name, ID, or designation...',
                    prefixIcon: const Icon(Icons.search, size: 18, color: AppColors.slate400),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.slate300)),
                    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.slate300)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: _deptFilterPopup(deptFilterItems),
              ),
            ],
          ),
        ),
        Expanded(
          child: filtered.isEmpty
              ? _emptyState('No members found', _search.isNotEmpty ? 'Try a different search term' : 'No members in this department')
              : Container(
                  margin: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.slate200),
                  ),
                  child: SingleChildScrollView(
                    child: SingleChildScrollView(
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
                          DataColumn(label: Text('Member ID')),
                          DataColumn(label: Text('Name')),
                          DataColumn(label: Text('Department')),
                          DataColumn(label: Text('Designation')),
                          DataColumn(label: Text('Role')),
                          DataColumn(label: Text('Status')),
                        ],
                        rows: filtered.map((e) {
                          final deptName = _deptNameForEmployee(e);
                          return DataRow(cells: [
                            DataCell(Text(e.employeeCode, style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w600, fontSize: 12, color: AppColors.slate700))),
                            DataCell(Text(e.fullName, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.slate900))),
                            DataCell(Text(deptName)),
                            DataCell(Text(e.designation ?? '—')),
                            DataCell(_roleBadge(e.roleName)),
                            DataCell(_statusBadge(e.status)),
                          ]);
                        }).toList(),
                      ),
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  String _deptNameForEmployee(EmployeeModel e) {
    if (e.departmentId == null) return 'Executive Office';
    final match = _departments.where((d) => d.id == e.departmentId);
    if (match.isNotEmpty) return match.first.name;
    return e.departmentId ?? '—';
  }

  Widget _deptFilterPopup(List<_FilterItem> items) {
    final currentLabel = items.firstWhere((i) => i.id == _deptFilter, orElse: () => items.first).label;
    return PopupMenuButton<String>(
      onSelected: (v) => setState(() => _deptFilter = v),
      offset: const Offset(0, 42),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      elevation: 4,
      itemBuilder: (_) => items.map((item) {
        final selected = item.id == _deptFilter;
        return PopupMenuItem<String>(
          value: item.id,
          height: 40,
          child: Row(
            children: [
              if (selected) const Icon(Icons.check, size: 14, color: AppColors.blue700) else const SizedBox(width: 14),
              const SizedBox(width: 8),
              Expanded(
                child: Text(item.label, style: TextStyle(fontSize: 13, fontWeight: selected ? FontWeight.w600 : FontWeight.w400, color: selected ? AppColors.blue700 : AppColors.slate700)),
              ),
            ],
          ),
        );
      }).toList(),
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
            Expanded(child: Text(currentLabel, style: const TextStyle(fontSize: 13, color: AppColors.slate900), overflow: TextOverflow.ellipsis)),
            const Icon(Icons.unfold_more, size: 16, color: AppColors.slate400),
          ],
        ),
      ),
    );
  }

  Widget _roleBadge(String role) {
    Color bg;
    Color fg;
    if (role.contains('Managing Director')) {
      bg = const Color(0xFFDBEAFE);
      fg = AppColors.blue800;
    } else if (role.contains('General Manager')) {
      bg = const Color(0xFFE0E7FF);
      fg = const Color(0xFF3730A3);
    } else if (role.contains('HOD')) {
      bg = AppColors.emerald50;
      fg = AppColors.emerald700;
    } else {
      bg = AppColors.slate100;
      fg = AppColors.slate700;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(4)),
      child: Text(role, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg)),
    );
  }

  Widget _statusBadge(String status) {
    final isActive = status == 'active';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isActive ? AppColors.emerald50 : status == 'pending' ? const Color(0xFFFEF3C7) : AppColors.red50,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6, height: 6,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive ? AppColors.emerald700 : status == 'pending' ? const Color(0xFFB45309) : AppColors.red600,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            status[0].toUpperCase() + status.substring(1),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: isActive ? AppColors.emerald700 : status == 'pending' ? const Color(0xFFB45309) : AppColors.red600),
          ),
        ],
      ),
    );
  }

  // ── Org Hierarchy Tab ──────────────────────────────────

  final Set<String> _expandedNodes = {};

  Widget _hierarchyTab() {
    final md = _employees.where((e) => e.isMD && e.isActive).toList();
    final gm = _employees.where((e) => e.isGM && e.isActive).toList();
    final hods = _employees.where((e) => e.isHOD && e.isActive).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.slate200),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Reporting Hierarchy Tree', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.slate900)),
                      SizedBox(height: 4),
                      Text('Expand or collapse management layers across MD, GM, and HODs', style: TextStyle(fontSize: 12, color: AppColors.slate500)),
                    ],
                  ),
                ),
                TextButton.icon(
                  onPressed: () => setState(() {
                    if (_expandedNodes.length == md.length + gm.length + hods.length) {
                      _expandedNodes.clear();
                    } else {
                      for (final e in [...md, ...gm, ...hods]) {
                        _expandedNodes.add(e.id);
                      }
                    }
                  }),
                  icon: Icon(
                    _expandedNodes.length == md.length + gm.length + hods.length ? Icons.unfold_less : Icons.unfold_more,
                    size: 16,
                  ),
                  label: Text(_expandedNodes.length == md.length + gm.length + hods.length ? 'Collapse All' : 'Expand All'),
                  style: TextButton.styleFrom(textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
            const SizedBox(height: 20),
            if (md.isEmpty && gm.isEmpty && hods.isEmpty)
              _emptyState('No hierarchy data', 'People will appear here as they sign up and get activated')
            else ...[
              // ── MD (depth 0) ──
              ...md.map((e) {
                return _treeNode(
                  emp: e,
                  depth: 0,
                  color: AppColors.blue700,
                  bg: AppColors.blue50,
                  borderColor: AppColors.blue100,
                  subtitle: 'Managing Director · ${e.employeeCode}',
                  childCount: gm.length + hods.length,
                  children: _expandedNodes.contains(e.id)
                      ? _buildGmChildren(gm, hods)
                      : null,
                );
              }),
              if (md.isEmpty) ..._buildGmChildren(gm, hods),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _buildGmChildren(
    List<EmployeeModel> gm,
    List<EmployeeModel> hods,
  ) {
    return [
      ...gm.map((e) {
        return _treeNode(
          emp: e,
          depth: 1,
          color: const Color(0xFF4338CA),
          bg: const Color(0xFFEEF2FF),
          borderColor: const Color(0xFFC7D2FE),
          subtitle: 'General Manager · ${e.employeeCode}',
          childCount: hods.length,
          children: _expandedNodes.contains(e.id)
              ? _buildHodChildren(hods)
              : null,
        );
      }),
      if (gm.isEmpty) ..._buildHodChildren(hods),
    ];
  }

  List<Widget> _buildHodChildren(List<EmployeeModel> hods) {
    final hodByDept = <String, EmployeeModel>{};
    for (final h in hods) {
      if (h.departmentId != null) hodByDept[h.departmentId!] = h;
    }

    final widgets = <Widget>[];
    for (final dept in _departments) {
      final hod = hodByDept[dept.id];

      if (hod != null) {
        widgets.add(_treeNode(
          emp: hod,
          depth: 2,
          color: AppColors.emerald700,
          bg: AppColors.emerald50,
          borderColor: AppColors.emerald200,
          subtitle: 'HOD · ${dept.name} · ${hod.employeeCode}',
          childCount: 0,
          children: null,
        ));
      } else {
        widgets.add(_deptPlaceholderNode(dept));
      }
    }

    for (final h in hods) {
      if (h.departmentId == null || !_departments.any((d) => d.id == h.departmentId)) {
        widgets.add(_treeNode(
          emp: h,
          depth: 2,
          color: AppColors.emerald700,
          bg: AppColors.emerald50,
          borderColor: AppColors.emerald200,
          subtitle: 'HOD · Unassigned · ${h.employeeCode}',
          childCount: 0,
          children: null,
        ));
      }
    }

    return widgets;
  }

  Widget _deptPlaceholderNode(DepartmentModel dept) {
    return Padding(
      padding: const EdgeInsets.only(left: 64, bottom: 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.slate50,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.slate200),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 18),
            const SizedBox(width: 8),
            Container(
              width: 30, height: 30,
              decoration: BoxDecoration(color: AppColors.slate300, borderRadius: BorderRadius.circular(6)),
              child: const Center(child: Icon(Icons.business, size: 14, color: Colors.white)),
            ),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(dept.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.slate700)),
                const Text('No HOD assigned', style: TextStyle(fontSize: 11, color: AppColors.slate400)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _treeNode({
    required EmployeeModel emp,
    required int depth,
    required Color color,
    required Color bg,
    required Color borderColor,
    required String subtitle,
    required int childCount,
    List<Widget>? children,
  }) {
    final isExpanded = _expandedNodes.contains(emp.id);
    final hasChildren = childCount > 0;

    return Padding(
      padding: EdgeInsets.only(left: depth * 32.0, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: hasChildren
                ? () => setState(() {
                    if (isExpanded) {
                      _expandedNodes.remove(emp.id);
                    } else {
                      _expandedNodes.add(emp.id);
                    }
                  })
                : null,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8), border: Border.all(color: borderColor)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasChildren)
                    Icon(isExpanded ? Icons.expand_less : Icons.expand_more, size: 18, color: color)
                  else
                    const SizedBox(width: 18),
                  const SizedBox(width: 8),
                  Container(
                    width: 30, height: 30,
                    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
                    child: Center(child: Text(emp.initials, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700))),
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(emp.fullName, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color)),
                        const SizedBox(height: 1),
                        Text(subtitle, style: const TextStyle(fontSize: 11, color: AppColors.slate500)),
                      ],
                    ),
                  ),
                  if (hasChildren) ...[
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: color.withAlpha(20), borderRadius: BorderRadius.circular(10)),
                      child: Text('$childCount direct', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, fontFamily: 'monospace', color: color)),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (children != null) ...children,
        ],
      ),
    );
  }

  Widget _emptyState(String title, String subtitle) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_outlined, size: 40, color: AppColors.slate300),
            const SizedBox(height: 8),
            Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.slate600)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.slate400)),
          ],
        ),
      ),
    );
  }
}

class _FilterItem {
  final String id;
  final String label;
  const _FilterItem(this.id, this.label);
}
