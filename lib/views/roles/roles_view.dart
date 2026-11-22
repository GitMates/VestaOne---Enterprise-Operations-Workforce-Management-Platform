import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

class RolesView extends StatefulWidget {
  const RolesView({super.key});

  @override
  State<RolesView> createState() => _RolesViewState();
}

class _RolesViewState extends State<RolesView> {
  String _selectedRole = 'md';

  static const _roles = [
    _RoleCard('md', 'Managing Director', 1, 'Full organizational authority with unrestricted access to all modules, settings, and audit logs'),
    _RoleCard('gm', 'General Manager', 1, 'Cross-department operational oversight, task management, and R&R monitoring'),
    _RoleCard('hod', 'HOD', 6, 'Department-scoped management of tasks, R&R checklists, queries, and attendance'),
  ];

  static const _permissionGroups = [
    _PermGroup('Dashboard', [
      _Perm('dashboard:view', 'View Role Dashboard', {'md', 'gm', 'hod'}),
    ]),
    _PermGroup('Organization', [
      _Perm('departments:view', 'View Departments', {'md', 'gm', 'hod'}),
      _Perm('departments:manage', 'Manage Departments', {'md', 'gm'}),
      _Perm('members:view', 'View Members', {'md', 'gm', 'hod'}),
      _Perm('members:manage', 'Manage Members', {'md', 'gm'}),
    ]),
    _PermGroup('Security', [
      _Perm('roles:manage', 'Manage Roles & Permissions', {'md'}),
    ]),
    _PermGroup('Tasks', [
      _Perm('tasks:view_all', 'View Organization Tasks', {'md', 'gm'}),
      _Perm('tasks:create', 'Create Tasks', {'md', 'gm', 'hod'}),
      _Perm('tasks:assign', 'Assign & Reassign Tasks', {'md', 'gm', 'hod'}),
      _Perm('tasks:update', 'Update Task Progress', {'md', 'gm', 'hod'}),
      _Perm('tasks:review', 'Approve / Reopen Tasks', {'md', 'gm', 'hod'}),
    ]),
    _PermGroup('R&R', [
      _Perm('rr:manage', 'Manage R&R & Generate Checklists', {'md', 'gm', 'hod'}),
      _Perm('rr:complete', 'Complete Checklists', {'md', 'gm', 'hod'}),
      _Perm('rr:review', 'Review Checklists', {'md', 'gm', 'hod'}),
      _Perm('rr:monitor', 'Monitor Compliance', {'md', 'gm'}),
    ]),
    _PermGroup('Attendance', [
      _Perm('attendance:self', 'Self Check-In / Check-Out', {'md', 'gm', 'hod'}),
      _Perm('attendance:manage', 'Manage & Correct Attendance', {'md', 'gm', 'hod'}),
    ]),
    _PermGroup('Reports', [
      _Perm('reports:view', 'View Reports & Analytics', {'md', 'gm', 'hod'}),
      _Perm('reports:export', 'Export CSV Reports', {'md', 'gm'}),
    ]),
    _PermGroup('Settings', [
      _Perm('settings:manage', 'Configure App Settings', {'md'}),
    ]),
    _PermGroup('Audit', [
      _Perm('audit:view', 'View Audit Logs', {'md'}),
    ]),
  ];

  int get _activePermCount {
    int count = 0;
    for (final g in _permissionGroups) {
      for (final p in g.perms) {
        if (p.enabledFor.contains(_selectedRole)) count++;
      }
    }
    return count;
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
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 800;
                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 320, child: _leftPanel()),
                      const SizedBox(width: 24),
                      Expanded(child: _rightPanel()),
                    ],
                  );
                }
                return Column(
                  children: [
                    _leftPanel(),
                    const SizedBox(height: 24),
                    _rightPanel(),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Role & Permission Management',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AppColors.slate900,
            letterSpacing: -0.3,
          ),
        ),
        SizedBox(height: 4),
        Text(
          'Granular RBAC matrix and backend-enforced MD-private task visibility rules',
          style: TextStyle(fontSize: 13, color: AppColors.slate600),
        ),
      ],
    );
  }

  Widget _leftPanel() {
    return Column(
      children: [
        ..._roles.map((role) {
          final selected = _selectedRole == role.id;
          return Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: InkWell(
              onTap: () => setState(() => _selectedRole = role.id),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: selected ? AppColors.blue600 : AppColors.slate200,
                    width: selected ? 1.5 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          role.name,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.slate900,
                          ),
                        ),
                        Text(
                          '${role.count} users',
                          style: const TextStyle(
                            fontSize: 12,
                            fontFamily: 'monospace',
                            color: AppColors.slate500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      role.description,
                      style: const TextStyle(fontSize: 12, color: AppColors.slate600),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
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
                  Icon(Icons.lock_outline, size: 14, color: AppColors.blue700),
                  const SizedBox(width: 8),
                  const Text(
                    'Task Visibility Policy',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.slate900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'General tasks follow Organization-wide, Department-only, or Assigned-users visibility. '
                'Tasks marked MD-private are strictly isolated on the backend and excluded from GM, HOD, '
                'and HOD queries, metrics, and exports.',
                style: TextStyle(fontSize: 12, color: AppColors.slate600, height: 1.5),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _rightPanel() {
    final roleName = _roles.firstWhere((r) => r.id == _selectedRole).name;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(Icons.shield_outlined, size: 16, color: AppColors.blue700),
                    const SizedBox(width: 8),
                    Text(
                      'Permissions for $roleName',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: AppColors.slate900,
                      ),
                    ),
                  ],
                ),
                Text(
                  '$_activePermCount active',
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
          ..._permissionGroups.expand((group) {
            return group.perms.map((perm) {
              final enabled = perm.enabledFor.contains(_selectedRole);
              return InkWell(
                onTap: () {},
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: const BoxDecoration(
                    border: Border(bottom: BorderSide(color: AppColors.slate100)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            Flexible(
                              child: Text(
                                perm.label,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.slate900,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '· ${group.name}',
                              style: const TextStyle(fontSize: 12, color: AppColors.slate500),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: Checkbox(
                          value: enabled,
                          onChanged: (_) {},
                          activeColor: AppColors.blue700,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            });
          }),
        ],
      ),
    );
  }
}

class _RoleCard {
  final String id;
  final String name;
  final int count;
  final String description;

  const _RoleCard(this.id, this.name, this.count, this.description);
}

class _PermGroup {
  final String name;
  final List<_Perm> perms;

  const _PermGroup(this.name, this.perms);
}

class _Perm {
  final String key;
  final String label;
  final Set<String> enabledFor;

  const _Perm(this.key, this.label, this.enabledFor);
}
