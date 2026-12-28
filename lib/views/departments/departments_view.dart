import 'package:flutter/material.dart';

import '../../backend/department_service.dart';
import '../../backend/employee_service.dart';
import '../../models/department_model.dart';
import '../../models/employee_model.dart';
import '../../theme/app_theme.dart';

class DepartmentsView extends StatefulWidget {
  final EmployeeModel currentUser;

  const DepartmentsView({super.key, required this.currentUser});

  @override
  State<DepartmentsView> createState() => _DepartmentsViewState();
}

class _DepartmentsViewState extends State<DepartmentsView>
    with SingleTickerProviderStateMixin {
  late TabController _tabCtl;
  Set<String> _deptFilter = {};
  Set<String> _roleFilter = {};
  Set<String> _statusFilter = {};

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

  List<DepartmentModel> get _activeDepartments => _departments.where((d) => d.active).toList();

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
      // Reload so the new department takes its sorted position right away
      // instead of moving there on the next activate/deactivate.
      await _loadData();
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

    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: dept.active ? AppColors.slate200 : AppColors.red200),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showDepartmentDetails(dept),
        child: Padding(
          padding: const EdgeInsets.all(20),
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
                      const SizedBox(width: 6),
                      PopupMenuButton<String>(
                        onSelected: (v) {
                          if (v == 'edit') {
                            _showEditDepartmentDialog(dept);
                          } else if (v == 'toggle') {
                            _toggleDeptActive(dept);
                          } else if (v == 'delete') {
                            _confirmDeleteDepartment(dept);
                          }
                        },
                        offset: const Offset(0, 36),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        elevation: 4,
                        padding: EdgeInsets.zero,
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'edit',
                            height: 38,
                            child: Row(
                              children: [
                                Icon(Icons.edit_outlined, size: 15, color: AppColors.slate600),
                                SizedBox(width: 8),
                                Text('Edit', style: TextStyle(fontSize: 13, color: AppColors.slate700)),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            value: 'toggle',
                            height: 38,
                            child: Row(
                              children: [
                                Icon(
                                  dept.active ? Icons.block : Icons.check_circle_outline,
                                  size: 15,
                                  color: dept.active ? AppColors.red600 : AppColors.emerald700,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  dept.active ? 'Deactivate' : 'Activate',
                                  style: TextStyle(fontSize: 13, color: dept.active ? AppColors.red600 : AppColors.emerald700),
                                ),
                              ],
                            ),
                          ),
                          // The database only lets the MD delete departments
                          if (widget.currentUser.isMD)
                            const PopupMenuItem(
                              value: 'delete',
                              height: 38,
                              child: Row(
                                children: [
                                  Icon(Icons.delete_outline, size: 15, color: AppColors.red600),
                                  SizedBox(width: 8),
                                  Text('Delete', style: TextStyle(fontSize: 13, color: AppColors.red600)),
                                ],
                              ),
                            ),
                        ],
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(borderRadius: BorderRadius.circular(4)),
                          child: const Icon(Icons.more_vert, size: 18, color: AppColors.slate400),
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
        ),
      ),
    );
  }

  Future<void> _toggleDeptActive(DepartmentModel dept) async {
    try {
      await _deptService.toggleActive(dept.id, !dept.active);
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${dept.name} ${dept.active ? 'deactivated' : 'activated'}'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed: $e'),
          backgroundColor: AppColors.red600,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  Future<void> _confirmDeleteDepartment(DepartmentModel dept) async {
    try {
      final deps = await _deptService.getDependencies(dept);
      if (!mounted) return;

      final blockers = [
        if (deps.members > 0) '${deps.members} member${deps.members == 1 ? '' : 's'}',
        if (deps.tasks > 0) '${deps.tasks} task${deps.tasks == 1 ? '' : 's'}',
        if (deps.queries > 0) '${deps.queries} ${deps.queries == 1 ? 'query' : 'queries'}',
      ];
      final blocked = blockers.isNotEmpty;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          title: Text(
            blocked ? 'Cannot delete ${dept.name}' : 'Delete ${dept.name}?',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.slate900),
          ),
          content: SizedBox(
            width: 400,
            child: Text(
              blocked
                  ? 'This department is still linked to ${blockers.join(', ')}. '
                      '${dept.active ? 'Deactivate it instead to hide it across the application and keep these records.' : 'It is already deactivated, so it stays hidden while these records are kept.'}'
                  : 'This permanently removes the department and cannot be undone.',
              style: const TextStyle(fontSize: 13, color: AppColors.slate600),
            ),
          ),
          actions: [
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(blocked ? 'Close' : 'Cancel'),
            ),
            if (!blocked)
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.red600),
                child: const Text('Delete'),
              ),
          ],
        ),
      );
      if (confirmed != true) return;

      await _deptService.deleteDepartment(dept.id);
      await _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${dept.name} deleted'),
          behavior: SnackBarBehavior.floating,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed: $e'),
          backgroundColor: AppColors.red600,
          behavior: SnackBarBehavior.floating,
        ));
      }
    }
  }

  void _showDepartmentDetails(DepartmentModel dept) {
    final members = _employees.where((e) => e.departmentId == dept.id).toList();

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        child: Container(
          width: 760,
          padding: const EdgeInsets.all(32),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(color: AppColors.blue50, borderRadius: BorderRadius.circular(8)),
                      child: const Icon(Icons.business_outlined, size: 22, color: AppColors.blue700),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(dept.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.slate900)),
                    ),
                    const SizedBox(width: 12),
                    _statusBadge(dept.active ? 'active' : 'inactive'),
                    const SizedBox(width: 12),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      tooltip: 'Close',
                      icon: const Icon(Icons.close, size: 20, color: AppColors.slate500),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                _detailLabel('Description'),
                Text(
                  dept.description.isEmpty ? 'No description added' : dept.description,
                  style: const TextStyle(fontSize: 14, height: 1.5, color: AppColors.slate700),
                ),
                const SizedBox(height: 24),
                Wrap(
                  spacing: 40,
                  runSpacing: 20,
                  children: [
                    _detailValue('Created', _fmtDate(dept.createdAt)),
                    _detailValue('Last Updated', _fmtDate(dept.updatedAt)),
                  ],
                ),
                const SizedBox(height: 24),
                const Divider(height: 1, color: AppColors.slate200),
                const SizedBox(height: 20),
                _detailLabel('Members (${members.length})'),
                if (members.isEmpty)
                  const Text('No members in this department', style: TextStyle(fontSize: 13, color: AppColors.slate400))
                else
                  ...members.map((e) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(e.fullName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.slate900)),
                                  Text('${e.employeeCode} · ${e.email}', style: const TextStyle(fontSize: 11, color: AppColors.slate500)),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            _roleBadge(e.roleName),
                            const SizedBox(width: 8),
                            _statusBadge(e.status),
                          ],
                        ),
                      )),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _detailLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate500)),
    );
  }

  Widget _detailValue(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _detailLabel(label),
        Text(value, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.slate900)),
      ],
    );
  }

  String _fmtDate(DateTime date) {
    final d = date.toLocal();
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  Future<void> _showEditDepartmentDialog(DepartmentModel dept) async {
    final nameCtl = TextEditingController(text: dept.name);
    final descCtl = TextEditingController(text: dept.description);
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        child: Container(
          width: 640,
          padding: const EdgeInsets.all(32),
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(color: AppColors.blue50, borderRadius: BorderRadius.circular(8)),
                        child: const Icon(Icons.edit_outlined, size: 18, color: AppColors.blue700),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Edit Department', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: AppColors.slate900)),
                            Text('Update ${dept.name}', style: const TextStyle(fontSize: 12, color: AppColors.slate500)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const Text('Department Name', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700)),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: nameCtl,
                    validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                    style: const TextStyle(fontSize: 13),
                    decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14)),
                  ),
                  const SizedBox(height: 20),
                  const Text('Description', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700)),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: descCtl,
                    minLines: 6,
                    maxLines: 10,
                    style: const TextStyle(fontSize: 13),
                    decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 14)),
                  ),
                  const SizedBox(height: 28),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      SizedBox(
                        height: 40,
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 20), textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      SizedBox(
                        height: 40,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            if (!formKey.currentState!.validate()) return;
                            try {
                              final updates = <String, dynamic>{};
                              final newName = nameCtl.text.trim();
                              final newDesc = descCtl.text.trim();
                              if (newName != dept.name) updates['name'] = newName;
                              if (newDesc != dept.description) updates['description'] = newDesc;
                              if (updates.isNotEmpty) {
                                await _deptService.updateDepartment(dept.id, updates);
                              }
                              if (ctx.mounted) Navigator.of(ctx).pop(true);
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
                          icon: const Icon(Icons.save_outlined, size: 14),
                          label: const Text('Save'),
                          style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 20), textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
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

    if (saved == true) {
      await _loadData();
    }
  }

  // ── Employees Tab ──────────────────────────────────────

  static const _memberColumnWidths = <int, TableColumnWidth>{
    0: FlexColumnWidth(2.0),
    1: FlexColumnWidth(1.5),
    2: FlexColumnWidth(1.0),
    3: FlexColumnWidth(0.8),
  };

  /// Registered members with an approved account. Sign-ups still waiting for
  /// approval cannot log in yet and are handled in User Management.
  List<EmployeeModel> get _registeredMembers => _employees.where((e) => !e.isPending).toList();

  String _statusLabel(EmployeeModel e) => e.status[0].toUpperCase() + e.status.substring(1);

  Widget _employeesTab() {
    final members = _registeredMembers;

    final deptOptions = [
      'Executive Office',
      ..._activeDepartments.map((d) => d.name),
      if (members.any((e) => _deptNameForEmployee(e) == '—')) '—',
    ];
    const roleOptions = ['Managing Director', 'General Manager', 'HOD'];
    const statusOptions = ['Active', 'Inactive'];

    // Ignore a selected department that has since been deactivated or renamed
    final deptFilter = _deptFilter.intersection(deptOptions.toSet());
    final filtered = members.where((e) =>
        (deptFilter.isEmpty || deptFilter.contains(_deptNameForEmployee(e))) &&
        (_roleFilter.isEmpty || _roleFilter.contains(e.roleName)) &&
        (_statusFilter.isEmpty || _statusFilter.contains(_statusLabel(e)))).toList();

    return Column(
      children: [
        Expanded(
          child: members.isEmpty
              ? _emptyState('No members found', 'People will appear here once their account is approved')
              : Container(
                  margin: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppColors.slate200),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        Table(
                          columnWidths: _memberColumnWidths,
                          children: [
                            TableRow(
                              decoration: const BoxDecoration(color: AppColors.slate50),
                              children: [
                                _memberHeaderCell('Full Name'),
                                _memberHeaderCell('Department', filter: _ColumnFilterButton(
                                  label: 'Department',
                                  options: deptOptions,
                                  selected: deptFilter,
                                  onApply: (v) => setState(() => _deptFilter = v),
                                )),
                                _memberHeaderCell('Role', filter: _ColumnFilterButton(
                                  label: 'Role',
                                  options: roleOptions,
                                  selected: _roleFilter,
                                  onApply: (v) => setState(() => _roleFilter = v),
                                )),
                                _memberHeaderCell('Status', filter: _ColumnFilterButton(
                                  label: 'Status',
                                  options: statusOptions,
                                  selected: _statusFilter,
                                  onApply: (v) => setState(() => _statusFilter = v),
                                )),
                              ],
                            ),
                          ],
                        ),
                        if (filtered.isEmpty)
                          _emptyState('No members found', 'No members match the selected filters')
                        else
                          _memberRows(filtered),
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _memberRows(List<EmployeeModel> members) {
    return Table(
      border: const TableBorder(horizontalInside: BorderSide(color: AppColors.slate100)),
      columnWidths: _memberColumnWidths,
      children: members.asMap().entries.map((entry) {
        final e = entry.value;
        return TableRow(
          decoration: BoxDecoration(color: entry.key.isEven ? Colors.white : const Color(0xFFFAFAFA)),
          children: [
            _memberCell(Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(e.fullName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.slate900)),
                Text(e.email, style: const TextStyle(fontSize: 11, color: AppColors.slate500)),
              ],
            )),
            _memberCell(Text(_deptNameForEmployee(e), style: const TextStyle(fontSize: 13, color: AppColors.slate700))),
            _memberCell(_roleBadge(e.roleName)),
            _memberCell(_statusBadge(e.status)),
          ],
        );
      }).toList(),
    );
  }

  Widget _memberHeaderCell(String text, {Widget? filter}) {
    return TableCell(
      verticalAlignment: TableCellVerticalAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Flexible(
              child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate600)),
            ),
            if (filter != null) ...[const SizedBox(width: 6), filter],
          ],
        ),
      ),
    );
  }

  Widget _memberCell(Widget child) {
    return TableCell(
      verticalAlignment: TableCellVerticalAlignment.middle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: child,
      ),
    );
  }

  String _deptNameForEmployee(EmployeeModel e) {
    if (e.departmentId == null) return e.isMD || e.isGM ? 'Executive Office' : '—';
    final match = _departments.where((d) => d.id == e.departmentId);
    if (match.isNotEmpty) return match.first.name;
    return '—';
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

    final hasHodLevel = hods.isNotEmpty || _activeDepartments.isNotEmpty;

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
            const Text('Reporting Hierarchy Tree', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.slate900)),
            const SizedBox(height: 4),
            const Text('Expand or collapse management layers across MD, GM, and HODs', style: TextStyle(fontSize: 12, color: AppColors.slate500)),
            const SizedBox(height: 20),
            if (md.isEmpty && gm.isEmpty && hods.isEmpty)
              _emptyState('No hierarchy data', 'People will appear here as they sign up and get activated')
            else ...[
              ...md.map((e) => _hierarchyNode(
                emp: e,
                depth: 0,
                roleLabel: 'Managing Director',
                color: AppColors.blue700,
                bg: AppColors.blue50,
                childCount: gm.length + hods.length,
                expandable: gm.isNotEmpty || hasHodLevel,
                children: _expandedNodes.contains(e.id)
                    ? _buildGmLevel(gm, hods)
                    : null,
              )),
              if (md.isEmpty) ..._buildGmLevel(gm, hods),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> _buildGmLevel(List<EmployeeModel> gm, List<EmployeeModel> hods) {
    return [
      ...gm.map((e) => _hierarchyNode(
        emp: e,
        depth: 1,
        roleLabel: 'General Manager',
        color: const Color(0xFF4338CA),
        bg: const Color(0xFFEEF2FF),
        childCount: hods.length,
        // Vacant departments are listed too, so this level opens without HODs
        expandable: hods.isNotEmpty || _activeDepartments.isNotEmpty,
        children: _expandedNodes.contains(e.id)
            ? _buildHodLevel(hods)
            : null,
      )),
      if (gm.isEmpty) ..._buildHodLevel(hods),
    ];
  }

  List<Widget> _buildHodLevel(List<EmployeeModel> hods) {
    final hodByDept = <String, EmployeeModel>{};
    for (final h in hods) {
      if (h.departmentId != null) hodByDept[h.departmentId!] = h;
    }

    final widgets = <Widget>[];
    for (final dept in _activeDepartments) {
      final hod = hodByDept[dept.id];
      if (hod != null) {
        widgets.add(_hierarchyNode(
          emp: hod,
          depth: 2,
          roleLabel: 'HOD · ${dept.name}',
          color: AppColors.emerald700,
          bg: AppColors.emerald50,
          childCount: 0,
          children: null,
        ));
      } else {
        widgets.add(_vacantNode(dept.name, 2));
      }
    }

    for (final h in hods) {
      if (h.departmentId == null || !_activeDepartments.any((d) => d.id == h.departmentId)) {
        final inDeactivatedDept = _departments.any((d) => d.id == h.departmentId);
        widgets.add(_hierarchyNode(
          emp: h,
          depth: 2,
          roleLabel: inDeactivatedDept ? 'HOD · Department deactivated' : 'HOD · Unassigned',
          color: AppColors.emerald700,
          bg: AppColors.emerald50,
          childCount: 0,
          children: null,
        ));
      }
    }

    return widgets;
  }

  Widget _hierarchyNode({
    required EmployeeModel emp,
    required int depth,
    required String roleLabel,
    required Color color,
    required Color bg,
    required int childCount,
    bool expandable = false,
    List<Widget>? children,
  }) {
    final isExpanded = _expandedNodes.contains(emp.id);

    return Container(
      margin: EdgeInsets.only(left: depth > 0 ? 24.0 : 0),
      padding: EdgeInsets.only(left: depth > 0 ? 16.0 : 0),
      decoration: depth > 0
          ? const BoxDecoration(border: Border(left: BorderSide(color: AppColors.slate200, width: 1.5)))
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 6),
          InkWell(
            onTap: expandable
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
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: color.withAlpha(40)),
              ),
              child: Row(
                children: [
                  if (expandable)
                    Icon(isExpanded ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_right, size: 20, color: color)
                  else
                    const SizedBox(width: 20),
                  const SizedBox(width: 8),
                  Container(
                    width: 32, height: 32,
                    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
                    child: Center(child: Text(emp.initials, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700))),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(child: Text(emp.fullName, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: color))),
                            const SizedBox(width: 8),
                            Text(emp.employeeCode, style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: AppColors.slate500)),
                          ],
                        ),
                        const SizedBox(height: 1),
                        Text(roleLabel, style: const TextStyle(fontSize: 11, color: AppColors.slate500)),
                      ],
                    ),
                  ),
                  _statusBadge(emp.status),
                  if (childCount > 0) ...[
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: color.withAlpha(20), borderRadius: BorderRadius.circular(10)),
                      child: Text('$childCount direct', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, fontFamily: 'monospace', color: color)),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (children != null) ...children,
          const SizedBox(height: 2),
        ],
      ),
    );
  }

  Widget _vacantNode(String deptName, int depth) {
    return Container(
      margin: EdgeInsets.only(left: depth > 0 ? 24.0 : 0),
      padding: EdgeInsets.only(left: depth > 0 ? 16.0 : 0),
      decoration: depth > 0
          ? const BoxDecoration(border: Border(left: BorderSide(color: AppColors.slate200, width: 1.5)))
          : null,
      child: Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 2),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.slate50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.slate200),
          ),
          child: Row(
            children: [
              const SizedBox(width: 20),
              const SizedBox(width: 8),
              Container(
                width: 32, height: 32,
                decoration: BoxDecoration(color: AppColors.slate300, borderRadius: BorderRadius.circular(6)),
                child: const Center(child: Icon(Icons.person_off_outlined, size: 16, color: Colors.white)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(deptName, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.slate600)),
                    const Text('No HOD assigned', style: TextStyle(fontSize: 11, color: AppColors.slate400)),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(4)),
                child: const Text('Vacant', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Color(0xFFB45309))),
              ),
            ],
          ),
        ),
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

/// Funnel icon for a table header that opens a checkbox menu. Changes only take
/// effect on Apply; closing the menu any other way discards them.
class _ColumnFilterButton extends StatefulWidget {
  final String label;
  final List<String> options;
  final Set<String> selected;
  final ValueChanged<Set<String>> onApply;

  const _ColumnFilterButton({
    required this.label,
    required this.options,
    required this.selected,
    required this.onApply,
  });

  @override
  State<_ColumnFilterButton> createState() => _ColumnFilterButtonState();
}

class _ColumnFilterButtonState extends State<_ColumnFilterButton> {
  static const _menuColor = Color(0xFF252B37);
  static const _menuBorder = Color(0xFF414651);

  final _menu = MenuController();
  Set<String> _draft = {};

  void _toggleMenu() {
    if (_menu.isOpen) {
      _menu.close();
      return;
    }
    setState(() => _draft = {...widget.selected});
    _menu.open();
  }

  void _toggleOption(String option) {
    setState(() {
      if (!_draft.remove(option)) _draft.add(option);
    });
  }

  @override
  Widget build(BuildContext context) {
    return MenuAnchor(
      controller: _menu,
      onClose: () {
        if (mounted) setState(() {});
      },
      alignmentOffset: const Offset(-12, 8),
      style: MenuStyle(
        backgroundColor: const WidgetStatePropertyAll(_menuColor),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(8),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
      ),
      menuChildren: [
        SizedBox(
          width: 220,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: SingleChildScrollView(
                  primary: false, // the menu already uses the primary scroll controller
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(children: widget.options.map(_optionRow).toList()),
                ),
              ),
              const Divider(height: 1, color: _menuBorder),
              Padding(
                padding: const EdgeInsets.all(12),
                child: SizedBox(
                  width: double.infinity,
                  height: 34,
                  child: ElevatedButton(
                    onPressed: () {
                      _menu.close();
                      widget.onApply({..._draft});
                    },
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    child: const Text('Apply'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
      child: Tooltip(
        message: 'Filter by ${widget.label}',
        child: InkWell(
          onTap: _toggleMenu,
          borderRadius: BorderRadius.circular(4),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: Icon(
              Icons.filter_list,
              size: 16,
              color: widget.selected.isNotEmpty || _menu.isOpen ? AppColors.blue700 : AppColors.slate500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _optionRow(String option) {
    return InkWell(
      onTap: () => _toggleOption(option),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: Checkbox(
                value: _draft.contains(option),
                onChanged: (_) => _toggleOption(option),
                activeColor: AppColors.blue600,
                checkColor: Colors.white,
                side: const BorderSide(color: _menuBorder, width: 1.5),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(option, style: const TextStyle(fontSize: 13, color: AppColors.slate200))),
          ],
        ),
      ),
    );
  }
}
