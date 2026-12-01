import 'package:flutter/material.dart';

import '../../backend/employee_service.dart';
import '../../backend/query_service.dart';
import '../../backend/reminder_service.dart';
import '../../controllers/auth_controller.dart';
import '../../models/employee_model.dart';
import '../../models/query_model.dart';
import '../../models/reminder_model.dart';
import '../../theme/app_theme.dart';
import '../attendance/attendance_view.dart';
import '../dashboard/dashboard_view.dart';
import '../departments/departments_view.dart';
import '../profile/profile_view.dart';
import '../roles/roles_view.dart';
import '../rr/rr_view.dart';
import '../settings/settings_view.dart';
import '../tasks/create_task_dialog.dart';
import '../tasks/tasks_view.dart';
import '../users/users_view.dart';

class AppShell extends StatefulWidget {
  final AuthController authController;

  const AppShell({super.key, required this.authController});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with SingleTickerProviderStateMixin {
  String _activePage = 'dashboard';
  int _dashboardKey = 0;
  final _queryService = QueryService();
  final _reminderService = ReminderService();
  List<QueryModel> _openQueries = [];
  List<ReminderModel> _reminders = [];
  late AnimationController _pulseCtrl;
  final _bellKey = GlobalKey();
  final _reminderKey = GlobalKey();

  EmployeeModel? get _user => widget.authController.currentUser;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000))..repeat(reverse: true);
    _loadNotifications();
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadNotifications() async {
    if (_user == null) return;
    try {
      final results = await Future.wait([
        _queryService.getQueriesAssignedToUser(_user!.id),
        _loadReminders(),
      ]);
      if (mounted) {
        final queries = results[0] as List<QueryModel>;
        setState(() => _openQueries = queries.where((q) => q.isOpen).toList());
      }
    } catch (_) {}
  }

  Future<void> _loadReminders() async {
    if (_user == null) return;
    try {
      List<ReminderModel> list;
      if (_user!.isMD) {
        list = await _reminderService.getRemindersForUser(_user!.id);
      } else if (_user!.isGM) {
        list = await _reminderService.getRemindersCreatedBy(_user!.id);
      } else {
        list = [];
      }
      list.sort((a, b) => a.sortWeight.compareTo(b.sortWeight));
      if (mounted) setState(() => _reminders = list);
    } catch (_) {}
  }

  List<_NavItem> get _navItems {
    final role = _user?.roleId ?? 'hod';
    if (role == 'md') {
      return [
        _NavItem('dashboard', 'Executive Dashboard', Icons.dashboard_outlined),
        _NavItem('departments', 'Departments', Icons.business_outlined),
        _NavItem('tasks', 'All Tasks', Icons.assignment_outlined),
        _NavItem('rr', 'Roles & Responsibilities', Icons.description_outlined),
        _NavItem('attendance', 'Attendance', Icons.calendar_today_outlined),
        _NavItem('users', 'User Management', Icons.people_outlined),
        _NavItem('roles', 'Roles & Permissions', Icons.shield_outlined),
        _NavItem('settings', 'Settings', Icons.settings_outlined),
      ];
    }
    if (role == 'gm') {
      return [
        _NavItem('dashboard', 'GM Dashboard', Icons.dashboard_outlined),
        _NavItem('departments', 'Departments', Icons.business_outlined),
        _NavItem('tasks', 'Task Management', Icons.assignment_outlined),
        _NavItem('rr', 'Roles & Responsibilities', Icons.description_outlined),
        _NavItem('attendance', 'Attendance', Icons.calendar_today_outlined),
      ];
    }
    return [
      _NavItem('dashboard', 'HOD Dashboard', Icons.dashboard_outlined),
      _NavItem('departments', 'Team & Org Hierarchy', Icons.business_outlined),
      _NavItem('tasks', 'Task Management', Icons.assignment_outlined),
      _NavItem('rr', 'Roles & Responsibilities', Icons.description_outlined),
      _NavItem('attendance', 'Attendance', Icons.calendar_today_outlined),
    ];
  }

  String get _pageTitle {
    switch (_activePage) {
      case 'dashboard':
        return 'Executive Dashboard';
      case 'departments':
        return 'Departments';
      case 'tasks':
        return 'All Tasks';
      case 'rr':
        return 'Roles & Responsibilities';
      case 'attendance':
        return 'Attendance Management';
      case 'users':
        return 'User Management';
      case 'roles':
        return 'Roles & Permissions';
      case 'settings':
        return 'Application Settings';
      case 'profile':
        return 'My Profile';
      default:
        return 'Dashboard';
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 1024;

    return Scaffold(
      drawer: isWide ? null : _buildDrawer(),
      body: Row(
        children: [
          if (isWide) _buildSidebar(),
          Expanded(
            child: Column(
              children: [
                _buildTopBar(isWide),
                Expanded(
                  child: Container(
                    color: AppColors.slate50,
                    child: _buildPage(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSidebar() {
    return Container(
      width: 260,
      color: Colors.white,
      child: Column(
        children: [
          _sidebarHeader(),
          Expanded(child: _sidebarNav()),
          _sidebarFooter(),
        ],
      ),
    );
  }

  Widget _sidebarHeader() {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.slate200)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppColors.slate900,
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Icon(Icons.business, color: Colors.white, size: 18),
          ),
          const SizedBox(width: 10),
          const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'VestaOne',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.slate900,
                  letterSpacing: -0.3,
                ),
              ),
              Text(
                'Vesta · Coimbatore',
                style: TextStyle(fontSize: 11, color: AppColors.slate500),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _sidebarNav() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: _navItems.map((item) {
        final active = item.id == _activePage;
        return Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Material(
            color: active ? AppColors.blue50 : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            child: InkWell(
              onTap: () {
                setState(() => _activePage = item.id);
                _loadNotifications();
              },
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(
                  children: [
                    Icon(
                      item.icon,
                      size: 18,
                      color:
                          active ? AppColors.blue700 : AppColors.slate500,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              active ? FontWeight.w600 : FontWeight.w500,
                          color: active
                              ? AppColors.blue800
                              : AppColors.slate700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _sidebarFooter() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.slate200)),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _activePage = 'profile'),
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: AppColors.slate900,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Center(
                      child: Text(
                        _user?.initials ?? '?',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _user?.fullName ?? '',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.slate900,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${_user?.roleName ?? ''} · View Profile',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.slate500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          InkWell(
            onTap: () => widget.authController.signOut(),
            borderRadius: BorderRadius.circular(6),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.logout, size: 14, color: AppColors.slate500),
                  SizedBox(width: 8),
                  Text(
                    'Sign Out',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AppColors.slate700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawer() {
    return Drawer(
      child: Column(
        children: [
          _sidebarHeader(),
          Expanded(child: _sidebarNav()),
          _sidebarFooter(),
        ],
      ),
    );
  }

  Widget _buildTopBar(bool isWide) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.slate200)),
      ),
      child: Row(
        children: [
          if (!isWide)
            Builder(
              builder: (ctx) => IconButton(
                icon: const Icon(Icons.menu, size: 20, color: AppColors.slate700),
                onPressed: () => Scaffold.of(ctx).openDrawer(),
                style: IconButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                    side: const BorderSide(color: AppColors.slate200),
                  ),
                ),
              ),
            ),
          if (!isWide) const SizedBox(width: 8),
          Text(
            'VestaOne',
            style: TextStyle(
              fontSize: 13,
              color: AppColors.slate500,
              fontWeight: isWide ? FontWeight.w400 : FontWeight.w600,
            ),
          ),
          if (isWide) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Text('/', style: TextStyle(color: AppColors.slate300)),
            ),
            Text(
              _pageTitle,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.slate900,
              ),
            ),
          ],
          const Spacer(),
          if (_user != null && (_user!.isMD || _user!.isGM)) ...[
            _reminderBell(),
            const SizedBox(width: 8),
          ],
          _notificationBell(),
          const SizedBox(width: 10),
          if (_user != null)
            SizedBox(
              height: 36,
              child: ElevatedButton.icon(
                onPressed: () async {
                  final created = await CreateTaskDialog.show(context, _user!);
                  if (created == true) {
                    setState(() => _dashboardKey++);
                    _loadNotifications();
                  }
                },
                icon: const Icon(Icons.add, size: 16),
                label: const Text('New Task'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _notificationBell() {
    final count = _openQueries.length;
    return InkWell(
      key: _bellKey,
      onTap: () => _showNotificationPanel(),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: count > 0 ? AppColors.red200 : AppColors.slate200),
          color: count > 0 ? AppColors.red50 : Colors.transparent,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(Icons.notifications_outlined, size: 15, color: count > 0 ? AppColors.red600 : AppColors.slate500),
                if (count > 0)
                  Positioned(
                    right: -3,
                    top: -3,
                    child: FadeTransition(
                      opacity: _pulseCtrl.drive(Tween(begin: 0.4, end: 1.0)),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: AppColors.red600,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 6),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                fontFamily: 'monospace',
                color: count > 0 ? AppColors.red600 : AppColors.slate700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showNotificationPanel() {
    final RenderBox box = _bellKey.currentContext!.findRenderObject() as RenderBox;
    final offset = box.localToGlobal(Offset.zero);

    showDialog(
      context: context,
      barrierColor: Colors.transparent,
      builder: (ctx) => Stack(
        children: [
          GestureDetector(onTap: () => Navigator.pop(ctx), child: Container(color: Colors.transparent)),
          Positioned(
            top: offset.dy + box.size.height + 8,
            right: MediaQuery.of(ctx).size.width - offset.dx - box.size.width,
            child: Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(10),
              shadowColor: Colors.black26,
              child: Container(
                width: 380,
                constraints: const BoxConstraints(maxHeight: 420),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.slate200),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: const BoxDecoration(
                        border: Border(bottom: BorderSide(color: AppColors.slate200)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.notifications_active, size: 16, color: AppColors.slate700),
                          const SizedBox(width: 8),
                          const Text('Notifications', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.slate900)),
                          const Spacer(),
                          if (_openQueries.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppColors.red50,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text('${_openQueries.length} open', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.red600)),
                            ),
                        ],
                      ),
                    ),
                    if (_openQueries.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(32),
                        child: Column(
                          children: [
                            Icon(Icons.check_circle_outline, size: 36, color: AppColors.slate300),
                            SizedBox(height: 8),
                            Text('All clear', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.slate500)),
                            Text('No pending queries', style: TextStyle(fontSize: 12, color: AppColors.slate400)),
                          ],
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          itemCount: _openQueries.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final q = _openQueries[i];
                            return InkWell(
                              onTap: () {
                                Navigator.pop(ctx);
                                setState(() => _activePage = 'tasks');
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      margin: const EdgeInsets.only(top: 2),
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEF3C7),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Icon(Icons.help_outline, size: 14, color: Color(0xFFB45309)),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(q.queryCode, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, fontFamily: 'monospace', color: AppColors.slate500)),
                                              const SizedBox(width: 6),
                                              Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                                decoration: BoxDecoration(
                                                  color: AppColors.red50,
                                                  borderRadius: BorderRadius.circular(4),
                                                ),
                                                child: const Text('OPEN', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: AppColors.red600)),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            q.taskTitle ?? 'Task',
                                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.slate900),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            q.reason,
                                            style: const TextStyle(fontSize: 12, color: AppColors.slate500),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Raised by ${q.raisedByName ?? 'Unknown'}',
                                            style: const TextStyle(fontSize: 11, color: AppColors.slate400),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _reminderBell() {
    final pending = _reminders.where((r) => r.isPending).toList();
    final count = pending.length;
    final hasOverdue = pending.any((r) => r.isOverdue);

    return InkWell(
      key: _reminderKey,
      onTap: () => _showReminderPanel(),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: hasOverdue ? AppColors.red200 : count > 0 ? const Color(0xFFFDE68A) : AppColors.slate200),
          color: hasOverdue ? AppColors.red50 : count > 0 ? const Color(0xFFFFFBEB) : Colors.transparent,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.alarm, size: 15, color: hasOverdue ? AppColors.red600 : count > 0 ? const Color(0xFFB45309) : AppColors.slate500),
            const SizedBox(width: 6),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                fontFamily: 'monospace',
                color: hasOverdue ? AppColors.red600 : count > 0 ? const Color(0xFFB45309) : AppColors.slate700,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showReminderPanel() {
    final RenderBox box = _reminderKey.currentContext!.findRenderObject() as RenderBox;
    final offset = box.localToGlobal(Offset.zero);

    showDialog(
      context: context,
      barrierColor: Colors.transparent,
      builder: (ctx) => Stack(
        children: [
          GestureDetector(onTap: () => Navigator.pop(ctx), child: Container(color: Colors.transparent)),
          Positioned(
            top: offset.dy + box.size.height + 8,
            right: MediaQuery.of(ctx).size.width - offset.dx - box.size.width,
            child: Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(10),
              shadowColor: Colors.black26,
              child: Container(
                width: 400,
                constraints: const BoxConstraints(maxHeight: 500),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.slate200),
                ),
                child: _ReminderPanelContent(
                  reminders: _reminders,
                  user: _user!,
                  reminderService: _reminderService,
                  onRefresh: () {
                    _loadReminders();
                    Navigator.pop(ctx);
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPage() {
    switch (_activePage) {
      case 'dashboard':
        return DashboardView(key: ValueKey(_dashboardKey), user: _user!);
      case 'departments':
        return const DepartmentsView();
      case 'tasks':
        return TasksView(currentUser: _user!);
      case 'rr':
        return const RRView();
      case 'attendance':
        return AttendanceView(currentUser: _user!);
      case 'users':
        return const UsersView();
      case 'roles':
        return const RolesView();
      case 'settings':
        return const SettingsView();
      case 'profile':
        return ProfileView(user: _user!);
      default:
        return _placeholderPage();
    }
  }

  Widget _placeholderPage() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.construction, size: 48, color: AppColors.slate300),
          const SizedBox(height: 16),
          Text(
            _pageTitle,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: AppColors.slate900,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'This module is under development.',
            style: TextStyle(fontSize: 14, color: AppColors.slate500),
          ),
        ],
      ),
    );
  }
}

class _NavItem {
  final String id;
  final String label;
  final IconData icon;

  _NavItem(this.id, this.label, this.icon);
}

class _ReminderPanelContent extends StatefulWidget {
  final List<ReminderModel> reminders;
  final EmployeeModel user;
  final ReminderService reminderService;
  final VoidCallback onRefresh;

  const _ReminderPanelContent({required this.reminders, required this.user, required this.reminderService, required this.onRefresh});

  @override
  State<_ReminderPanelContent> createState() => _ReminderPanelContentState();
}

class _ReminderPanelContentState extends State<_ReminderPanelContent> {
  bool _showCreate = false;
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  DateTime _dueDate = DateTime.now().add(const Duration(days: 1));
  String _priority = 'medium';
  bool _saving = false;
  String? _mdUserId;

  @override
  void initState() {
    super.initState();
    if (widget.user.isGM) _findMdUser();
  }

  Future<void> _findMdUser() async {
    try {
      final md = await EmployeeService().getMdUser();
      if (md != null && mounted) setState(() => _mdUserId = md.id);
    } catch (_) {}
  }

  Future<void> _createReminder() async {
    if (_titleCtrl.text.trim().isEmpty || _mdUserId == null) return;
    setState(() => _saving = true);
    try {
      await widget.reminderService.createReminder(
        title: _titleCtrl.text.trim(),
        description: _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
        dueDate: _dueDate,
        priority: _priority,
        createdBy: widget.user.id,
        assignedTo: _mdUserId!,
      );
      widget.onRefresh();
    } catch (e) {
      setState(() => _saving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Failed: $e'), backgroundColor: AppColors.red600, behavior: SnackBarBehavior.floating));
      }
    }
  }

  Future<void> _markComplete(ReminderModel r) async {
    try {
      await widget.reminderService.markCompleted(r.id);
      widget.onRefresh();
    } catch (_) {}
  }

  Future<void> _dismiss(ReminderModel r) async {
    try {
      await widget.reminderService.markDismissed(r.id);
      widget.onRefresh();
    } catch (_) {}
  }

  String _fmtDate(DateTime d) => '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pending = widget.reminders.where((r) => r.isPending).toList();
    final completed = widget.reminders.where((r) => r.isCompleted).toList();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.slate200))),
          child: Row(
            children: [
              const Icon(Icons.alarm, size: 16, color: AppColors.slate700),
              const SizedBox(width: 8),
              const Text('Reminders', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.slate900)),
              const Spacer(),
              if (pending.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(10)),
                  child: Text('${pending.length} pending', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFFB45309))),
                ),
              if (widget.user.isGM) ...[
                const SizedBox(width: 8),
                SizedBox(
                  height: 28,
                  child: OutlinedButton.icon(
                    onPressed: () => setState(() => _showCreate = !_showCreate),
                    icon: Icon(_showCreate ? Icons.close : Icons.add, size: 14),
                    label: Text(_showCreate ? 'Cancel' : 'New'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                      side: const BorderSide(color: AppColors.blue300),
                      foregroundColor: AppColors.blue700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        if (_showCreate && widget.user.isGM) _createForm(),
        if (pending.isEmpty && completed.isEmpty && !_showCreate)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Column(
              children: [
                Icon(Icons.alarm_off, size: 36, color: AppColors.slate300),
                SizedBox(height: 8),
                Text('No reminders', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.slate500)),
                Text('All clear for now', style: TextStyle(fontSize: 12, color: AppColors.slate400)),
              ],
            ),
          )
        else
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 4),
              children: [
                ...pending.map((r) => _reminderTile(r, isPending: true)),
                if (completed.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    color: AppColors.slate50,
                    child: Text('Completed (${completed.length})', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.slate500)),
                  ),
                  ...completed.map((r) => _reminderTile(r, isPending: false)),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _createForm() {
    final priorityItems = <(String, String, Color)>[
      ('high', 'High', AppColors.red600),
      ('medium', 'Medium', const Color(0xFFB45309)),
      ('low', 'Low', AppColors.slate500),
    ];
    final currentLabel = priorityItems.firstWhere((i) => i.$1 == _priority);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: const BoxDecoration(color: Color(0xFFF8FAFC), border: Border(bottom: BorderSide(color: AppColors.slate200))),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Assign Reminder to MD', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700)),
          const SizedBox(height: 10),
          TextField(
            controller: _titleCtrl,
            style: const TextStyle(fontSize: 13),
            decoration: const InputDecoration(hintText: 'Reminder title', isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _descCtrl,
            style: const TextStyle(fontSize: 13),
            maxLines: 2,
            decoration: const InputDecoration(hintText: 'Description (optional)', isDense: true, contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _dueDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (picked != null) setState(() => _dueDate = picked);
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.slate300)),
                    child: Row(
                      children: [
                        const Icon(Icons.calendar_today, size: 14, color: AppColors.slate500),
                        const SizedBox(width: 8),
                        Text(_fmtDate(_dueDate), style: const TextStyle(fontSize: 12, fontFamily: 'monospace', color: AppColors.slate700)),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              PopupMenuButton<String>(
                onSelected: (v) => setState(() => _priority = v),
                offset: const Offset(0, 36),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                itemBuilder: (_) => priorityItems.map((item) {
                  final selected = item.$1 == _priority;
                  return PopupMenuItem<String>(
                    value: item.$1,
                    height: 36,
                    child: Row(
                      children: [
                        Container(width: 8, height: 8, decoration: BoxDecoration(color: item.$3, shape: BoxShape.circle)),
                        const SizedBox(width: 8),
                        Text(item.$2, style: TextStyle(fontSize: 13, fontWeight: selected ? FontWeight.w600 : FontWeight.w400, color: selected ? AppColors.blue700 : AppColors.slate700)),
                      ],
                    ),
                  );
                }).toList(),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.slate300)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(width: 8, height: 8, decoration: BoxDecoration(color: currentLabel.$3, shape: BoxShape.circle)),
                      const SizedBox(width: 8),
                      Text(currentLabel.$2, style: const TextStyle(fontSize: 12, color: AppColors.slate700)),
                      const SizedBox(width: 6),
                      const Icon(Icons.unfold_more, size: 14, color: AppColors.slate400),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 36,
            child: ElevatedButton(
              onPressed: _saving || _mdUserId == null ? null : _createReminder,
              style: ElevatedButton.styleFrom(textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              child: Text(_saving ? 'Saving...' : _mdUserId == null ? 'Loading MD...' : 'Assign Reminder'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _reminderTile(ReminderModel r, {required bool isPending}) {
    final priorityColor = switch (r.priority) {
      'high' => AppColors.red600,
      'medium' => const Color(0xFFB45309),
      'low' => AppColors.slate500,
      _ => AppColors.slate500,
    };

    final daysColor = r.isOverdue ? AppColors.red600 : r.daysRemaining <= 1 ? const Color(0xFFB45309) : AppColors.slate500;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.slate100))),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 2),
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: isPending ? (r.isOverdue ? AppColors.red50 : const Color(0xFFFEF3C7)) : AppColors.emerald50,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Icon(
              isPending ? (r.isOverdue ? Icons.alarm : Icons.alarm_on) : Icons.check_circle_outline,
              size: 14,
              color: isPending ? (r.isOverdue ? AppColors.red600 : const Color(0xFFB45309)) : AppColors.emerald700,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: priorityColor, shape: BoxShape.circle)),
                    const SizedBox(width: 6),
                    Text(r.priority.toUpperCase(), style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: priorityColor, letterSpacing: 0.5)),
                    const Spacer(),
                    if (isPending)
                      Text(r.daysRemainingText, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: daysColor)),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  r.title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: isPending ? AppColors.slate900 : AppColors.slate500,
                    decoration: isPending ? null : TextDecoration.lineThrough,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (r.description != null && r.description!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(r.description!, style: const TextStyle(fontSize: 12, color: AppColors.slate500), maxLines: 2, overflow: TextOverflow.ellipsis),
                ],
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text('Due: ${_fmtDate(r.dueDate)}', style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: AppColors.slate400)),
                    if (r.createdByName != null) ...[
                      const SizedBox(width: 8),
                      Text('by ${r.createdByName}', style: const TextStyle(fontSize: 11, color: AppColors.slate400)),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (isPending) ...[
            const SizedBox(width: 8),
            Column(
              children: [
                if (widget.user.isMD)
                  SizedBox(
                    width: 28, height: 28,
                    child: IconButton(
                      onPressed: () => _markComplete(r),
                      icon: const Icon(Icons.check, size: 14),
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.emerald50,
                        foregroundColor: AppColors.emerald700,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      ),
                      tooltip: 'Mark done',
                    ),
                  ),
                const SizedBox(height: 4),
                SizedBox(
                  width: 28, height: 28,
                  child: IconButton(
                    onPressed: () => _dismiss(r),
                    icon: const Icon(Icons.close, size: 14),
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.slate50,
                      foregroundColor: AppColors.slate500,
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    ),
                    tooltip: 'Dismiss',
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
