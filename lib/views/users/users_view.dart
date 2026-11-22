import 'package:flutter/material.dart';

import '../../backend/department_service.dart';
import '../../backend/employee_service.dart';
import '../../models/department_model.dart';
import '../../models/employee_model.dart';
import '../../theme/app_theme.dart';

class UsersView extends StatefulWidget {
  const UsersView({super.key});

  @override
  State<UsersView> createState() => _UsersViewState();
}

class _UsersViewState extends State<UsersView> {
  final _employeeService = EmployeeService();
  final _deptService = DepartmentService();

  List<EmployeeModel> _users = [];
  List<DepartmentModel> _departments = [];
  bool _loading = true;
  String _filter = 'all';
  String _search = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _employeeService.getAllEmployees(),
        _deptService.getActiveDepartments(),
      ]);
      setState(() {
        _users = results[0] as List<EmployeeModel>;
        _departments = results[1] as List<DepartmentModel>;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  List<EmployeeModel> get _filtered {
    var list = _users.toList();
    if (_filter != 'all') {
      list = list.where((u) => u.status == _filter).toList();
    }
    if (_search.isNotEmpty) {
      final q = _search.toLowerCase();
      list = list.where((u) =>
          u.fullName.toLowerCase().contains(q) ||
          u.employeeCode.toLowerCase().contains(q) ||
          u.email.toLowerCase().contains(q)).toList();
    }
    return list;
  }

  int _countByStatus(String status) =>
      _users.where((u) => u.status == status).length;

  String _deptName(EmployeeModel u) {
    if (u.isMD) return 'Managing Director';
    if (u.isGM) return 'General Manager';
    if (u.departmentId == null) return '—';
    final match = _departments.where((d) => d.id == u.departmentId);
    return match.isNotEmpty ? match.first.name : '—';
  }

  Future<void> _activate(EmployeeModel user) async {
    try {
      await _employeeService.activateEmployee(user.id);
      _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${user.fullName} has been activated'),
          backgroundColor: AppColors.emerald700,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed to activate: $e'),
          backgroundColor: AppColors.red600,
        ));
      }
    }
  }

  Future<void> _deactivate(EmployeeModel user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        title: const Text('Deactivate User', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        content: Text('Are you sure you want to deactivate ${user.fullName}? They will lose access to VestaOne.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.red600),
            child: const Text('Deactivate'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _employeeService.deactivateEmployee(user.id);
      _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${user.fullName} has been deactivated'),
          backgroundColor: const Color(0xFFB45309),
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed to deactivate: $e'),
          backgroundColor: AppColors.red600,
        ));
      }
    }
  }

  Future<void> _remove(EmployeeModel user) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        title: const Text('Remove User', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.red600)),
        content: Text('Permanently remove ${user.fullName}? This action cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.red600),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _employeeService.removeEmployee(user.id);
      _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${user.fullName} has been removed'),
          backgroundColor: AppColors.red600,
        ));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Failed to remove: $e'),
          backgroundColor: AppColors.red600,
        ));
      }
    }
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
            _filterTabs(),
            const SizedBox(height: 16),
            _searchBar(),
            const SizedBox(height: 20),
            if (_loading)
              const Center(child: Padding(
                padding: EdgeInsets.all(48),
                child: CircularProgressIndicator(),
              ))
            else if (_filtered.isEmpty)
              _emptyState()
            else
              _userTable(),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'User Management',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AppColors.slate900,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Activate pending signups, manage access, and control organizational membership',
                style: const TextStyle(fontSize: 13, color: AppColors.slate600),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        OutlinedButton.icon(
          onPressed: _loadData,
          icon: const Icon(Icons.refresh, size: 16),
          label: const Text('Refresh'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  Widget _filterTabs() {
    final tabs = [
      ('all', 'All', _users.length),
      ('pending', 'Pending Approval', _countByStatus('pending')),
      ('active', 'Active', _countByStatus('active')),
      ('inactive', 'Inactive', _countByStatus('inactive')),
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
          final active = _filter == tab.$1;
          final isPending = tab.$1 == 'pending' && tab.$3 > 0;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: InkWell(
              onTap: () => setState(() => _filter = tab.$1),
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
                    Text(
                      '${tab.$2} (${tab.$3})',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: active ? AppColors.slate900 : AppColors.slate600,
                      ),
                    ),
                    if (isPending) ...[
                      const SizedBox(width: 6),
                      Container(
                        width: 8, height: 8,
                        decoration: const BoxDecoration(
                          color: Color(0xFFD97706),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _searchBar() {
    return SizedBox(
      width: 360,
      child: TextField(
        onChanged: (v) => setState(() => _search = v),
        decoration: InputDecoration(
          hintText: 'Search by name, ID, or email...',
          prefixIcon: const Icon(Icons.search, size: 18, color: AppColors.slate400),
          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.slate300)),
          enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.slate300)),
        ),
      ),
    );
  }

  Widget _userTable() {
    final rows = _filtered;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          headingRowHeight: 44,
          dataRowMinHeight: 56,
          dataRowMaxHeight: 56,
          columnSpacing: 28,
          horizontalMargin: 20,
          headingTextStyle: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: AppColors.slate600,
          ),
          dataTextStyle: const TextStyle(fontSize: 13, color: AppColors.slate700),
          columns: const [
            DataColumn(label: Text('Member Code')),
            DataColumn(label: Text('Name')),
            DataColumn(label: Text('Email')),
            DataColumn(label: Text('Role')),
            DataColumn(label: Text('Department')),
            DataColumn(label: Text('Status')),
            DataColumn(label: Text('Signed Up')),
            DataColumn(label: Text('Actions')),
          ],
          rows: rows.map((u) {
            final isPending = u.isPending;
            return DataRow(
              color: isPending
                  ? WidgetStateProperty.all(const Color(0xFFFFFBEB))
                  : null,
              cells: [
                DataCell(Text(
                  u.employeeCode,
                  style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w600, fontSize: 12),
                )),
                DataCell(Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 28, height: 28,
                      decoration: BoxDecoration(
                        color: isPending ? const Color(0xFFD97706) : AppColors.slate900,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Center(child: Text(
                        u.initials,
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                      )),
                    ),
                    const SizedBox(width: 10),
                    Text(u.fullName, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.slate900)),
                  ],
                )),
                DataCell(Text(u.email, style: const TextStyle(fontSize: 12))),
                DataCell(_roleBadge(u.roleName)),
                DataCell(Text(_deptName(u))),
                DataCell(_statusBadge(u.status)),
                DataCell(Text(
                  '${u.createdAt.day.toString().padLeft(2, '0')}-${u.createdAt.month.toString().padLeft(2, '0')}-${u.createdAt.year}',
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                )),
                DataCell(_actionButtons(u)),
              ],
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _roleBadge(String role) {
    Color bg;
    Color fg;
    if (role == 'Managing Director') {
      bg = AppColors.blue50;
      fg = AppColors.blue700;
    } else if (role == 'General Manager') {
      bg = const Color(0xFFEEF2FF);
      fg = const Color(0xFF4338CA);
    } else {
      bg = AppColors.emerald50;
      fg = AppColors.emerald700;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Text(role, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg)),
    );
  }

  Widget _statusBadge(String status) {
    Color bg;
    Color fg;
    IconData icon;
    switch (status) {
      case 'active':
        bg = AppColors.emerald50;
        fg = AppColors.emerald700;
        icon = Icons.check_circle;
        break;
      case 'pending':
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFB45309);
        icon = Icons.schedule;
        break;
      case 'inactive':
        bg = AppColors.red50;
        fg = AppColors.red600;
        icon = Icons.block;
        break;
      default:
        bg = AppColors.slate100;
        fg = AppColors.slate600;
        icon = Icons.help_outline;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4),
          Text(
            status[0].toUpperCase() + status.substring(1),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
          ),
        ],
      ),
    );
  }

  Widget _actionButtons(EmployeeModel user) {
    if (user.isMD) return const SizedBox.shrink();

    if (user.isPending) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _actionBtn('Activate', AppColors.emerald700, Icons.check_circle_outline, () => _activate(user)),
          const SizedBox(width: 8),
          _actionBtn('Remove', AppColors.red600, Icons.delete_outline, () => _remove(user)),
        ],
      );
    }
    if (user.isActive) {
      return _actionBtn('Deactivate', AppColors.red600, Icons.block, () => _deactivate(user));
    }
    return _actionBtn('Activate', AppColors.emerald700, Icons.check_circle_outline, () => _activate(user));
  }

  Widget _actionBtn(String label, Color color, IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text(label, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color)),
          ],
        ),
      ),
    );
  }

  Widget _emptyState() {
    final msg = _filter == 'pending'
        ? 'No pending signups waiting for approval'
        : _search.isNotEmpty
            ? 'No users match your search'
            : 'No users found';
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _filter == 'pending' ? Icons.check_circle_outline : Icons.people_outline,
              size: 40,
              color: AppColors.slate300,
            ),
            const SizedBox(height: 8),
            Text(msg, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.slate600)),
            const SizedBox(height: 4),
            const Text(
              'Users will appear here as they sign up with the organization secret code',
              style: TextStyle(fontSize: 12, color: AppColors.slate400),
            ),
          ],
        ),
      ),
    );
  }
}
