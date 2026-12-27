import React, { useCallback, useEffect, useMemo, useState } from 'react';
import {
  BarChart3,
  Bell,
  Building2,
  CalendarCheck,
  CheckSquare,
  ClipboardList,
  FileText,
  LayoutDashboard,
  Lock,
  LogOut,
  Menu,
  Network,
  Plus,
  Settings,
  Shield,
  User,
  Users,
  X,
} from 'lucide-react';
import {
  apiFetch,
  clearStoredToken,
  getInitials,
  getStoredToken,
  getTodayISTClient,
  setStoredToken,
} from './lib/api';
import { AttendanceView } from './components/AttendanceView';
import { DashboardView } from './components/DashboardView';
import {
  AuditLogsView,
  NotificationsView,
  ReportsView,
  RolesPermissionsView,
  SettingsView,
} from './components/GovernanceViews';
import { LoginView } from './components/LoginView';
import { OrganizationView } from './components/OrganizationView';
import { RRManagementView } from './components/RRManagementView';
import { TaskManagementView } from './components/TaskManagementView';
import type {
  AttendanceRecord,
  AuditLog,
  ChecklistInstance,
  DashboardSummary,
  Department,
  Employee,
  NotificationItem,
  OrganizationSettings,
  Responsibility,
  RoleDefinition,
  RRTemplate,
  TaskItem,
} from './types/vesta';

type NavPage =
  | 'dashboard'
  | 'departments'
  | 'employees'
  | 'hierarchy'
  | 'tasks'
  | 'my-tasks'
  | 'team-tasks'
  | 'md-private'
  | 'rr-templates'
  | 'rr-responsibilities'
  | 'rr-monitoring'
  | 'my-responsibilities'
  | 'my-checklist'
  | 'attendance'
  | 'reports'
  | 'roles'
  | 'notifications'
  | 'settings'
  | 'audit-logs'
  | 'my-profile';

interface NavItem {
  id: NavPage;
  label: string;
  icon: React.FC<{ className?: string }>;
  badge?: number;
}

export default function App() {
  const [authChecking, setAuthChecking] = useState(true);
  const [currentUser, setCurrentUser] = useState<Employee | null>(null);
  const [currentRole, setCurrentRole] = useState<RoleDefinition | null>(null);
  const [activePage, setActivePage] = useState<NavPage>('dashboard');
  const [mobileMenuOpen, setMobileMenuOpen] = useState(false);

  // Domain state loaded from Express backend
  const [dashboard, setDashboard] = useState<DashboardSummary | null>(null);
  const [departments, setDepartments] = useState<Department[]>([]);
  const [employees, setEmployees] = useState<Employee[]>([]);
  const [roles, setRoles] = useState<RoleDefinition[]>([]);
  const [tasks, setTasks] = useState<TaskItem[]>([]);
  const [rrTemplates, setRrTemplates] = useState<RRTemplate[]>([]);
  const [responsibilities, setResponsibilities] = useState<Responsibility[]>([]);
  const [checklists, setChecklists] = useState<ChecklistInstance[]>([]);
  const [attendance, setAttendance] = useState<AttendanceRecord[]>([]);
  const [notifications, setNotifications] = useState<NotificationItem[]>([]);
  const [auditLogs, setAuditLogs] = useState<AuditLog[]>([]);
  const [settings, setSettings] = useState<OrganizationSettings | null>(null);
  const [dataLoading, setDataLoading] = useState(false);

  // Task Modal / Drawer shared state
  const [selectedTask, setSelectedTask] = useState<TaskItem | null>(null);
  const [createTaskModalOpen, setCreateTaskModalOpen] = useState(false);

  const loadWorkspaceData = useCallback(async (user: Employee) => {
    setDataLoading(true);
    try {
      const [dashRes, deptRes, empRes, roleRes, taskRes, rrRes, attRes, notifRes, setRes] =
        await Promise.all([
          apiFetch<DashboardSummary>('/api/dashboard'),
          apiFetch<{ departments: Department[] }>('/api/departments'),
          apiFetch<{ employees: Employee[] }>('/api/employees'),
          apiFetch<{ roles: RoleDefinition[] }>('/api/roles'),
          apiFetch<{ tasks: TaskItem[] }>('/api/tasks'),
          apiFetch<{
            templates: RRTemplate[];
            responsibilities: Responsibility[];
            checklists: ChecklistInstance[];
          }>('/api/rr/overview'),
          apiFetch<{ records: AttendanceRecord[] }>('/api/attendance'),
          apiFetch<{ notifications: NotificationItem[] }>('/api/notifications'),
          apiFetch<{ settings: OrganizationSettings }>('/api/settings'),
        ]);

      setDashboard(dashRes);
      setDepartments(deptRes.departments);
      setEmployees(empRes.employees);
      setRoles(roleRes.roles);
      setTasks(taskRes.tasks);
      setRrTemplates(rrRes.templates);
      setResponsibilities(rrRes.responsibilities);
      setChecklists(rrRes.checklists);
      setAttendance(attRes.records);
      setNotifications(notifRes.notifications);
      setSettings(setRes.settings);

      if (user.roleId === 'md') {
        const auditRes = await apiFetch<{ auditLogs: AuditLog[] }>('/api/audit-logs');
        setAuditLogs(auditRes.auditLogs);
      } else {
        setAuditLogs([]);
      }
    } finally {
      setDataLoading(false);
    }
  }, []);

  useEffect(() => {
    const token = getStoredToken();
    if (!token) {
      setAuthChecking(false);
      return;
    }
    apiFetch<{ user: Employee; role: RoleDefinition }>('/api/auth/me')
      .then(async (res) => {
        setCurrentUser(res.user);
        setCurrentRole(res.role);
        await loadWorkspaceData(res.user);
      })
      .catch(() => {
        clearStoredToken();
      })
      .finally(() => {
        setAuthChecking(false);
      });
  }, [loadWorkspaceData]);

  async function handleLoginSuccess(
    token: string,
    user: Employee,
    role: RoleDefinition,
    remember: boolean,
  ) {
    setStoredToken(token, remember);
    setCurrentUser(user);
    setCurrentRole(role);
    setActivePage('dashboard');
    await loadWorkspaceData(user);
  }

  async function handleLogout() {
    try {
      await apiFetch('/api/auth/logout', { method: 'POST' });
    } catch {
      // ignore
    }
    clearStoredToken();
    setCurrentUser(null);
    setCurrentRole(null);
    setDashboard(null);
    setSelectedTask(null);
  }

  const unreadNotifCount = notifications.filter((n) => !n.isRead).length;

  // Streamlined role-based sidebar navigation
  const navItems: NavItem[] = useMemo(() => {
    if (!currentUser) return [];
    if (currentUser.roleId === 'md') {
      return [
        { id: 'dashboard', label: 'Executive Dashboard', icon: LayoutDashboard },
        { id: 'departments', label: 'Departments', icon: Building2 },
        { id: 'tasks', label: 'All Tasks', icon: ClipboardList },
        { id: 'rr-responsibilities', label: 'Roles & Responsibilities', icon: FileText },
        { id: 'attendance', label: 'Attendance', icon: CalendarCheck },
        { id: 'roles', label: 'Roles & Permissions', icon: Shield },
        { id: 'settings', label: 'Settings', icon: Settings },
      ];
    }
    if (currentUser.roleId === 'gm') {
      return [
        { id: 'dashboard', label: 'GM Dashboard', icon: LayoutDashboard },
        { id: 'departments', label: 'Departments', icon: Building2 },
        { id: 'tasks', label: 'Task Management', icon: ClipboardList },
        { id: 'rr-responsibilities', label: 'Roles & Responsibilities', icon: FileText },
        { id: 'attendance', label: 'Attendance', icon: CalendarCheck },
      ];
    }
    if (currentUser.roleId === 'hod') {
      return [
        { id: 'dashboard', label: 'Department Dashboard', icon: LayoutDashboard },
        { id: 'departments', label: 'Team Members & Org', icon: Building2 },
        { id: 'team-tasks', label: 'Task Management', icon: ClipboardList },
        { id: 'rr-responsibilities', label: 'Roles & Responsibilities', icon: FileText },
        { id: 'attendance', label: 'Attendance', icon: CalendarCheck },
      ];
    }
    return [
      { id: 'dashboard', label: 'Employee Dashboard', icon: LayoutDashboard },
      { id: 'my-tasks', label: 'My Tasks', icon: ClipboardList },
      { id: 'my-checklist', label: 'Roles & Responsibilities', icon: FileText },
      { id: 'attendance', label: 'My Attendance', icon: CalendarCheck },
      { id: 'my-profile', label: 'My Profile', icon: User },
    ];
  }, [currentUser]);

  if (authChecking) {
    return (
      <div className="min-h-screen bg-slate-50 flex items-center justify-center text-sm text-slate-600">
        Loading VestaOne workspace...
      </div>
    );
  }

  if (!currentUser) {
    return <LoginView onLoginSuccess={handleLoginSuccess} />;
  }

  function isNavItemActive(itemId: NavPage): boolean {
    if (itemId === activePage) return true;
    if (itemId === 'departments' && (activePage === 'employees' || activePage === 'hierarchy')) {
      return true;
    }
    if (
      (itemId === 'tasks' || itemId === 'team-tasks') &&
      (activePage === 'tasks' ||
        activePage === 'my-tasks' ||
        activePage === 'team-tasks' ||
        activePage === 'md-private')
    ) {
      return true;
    }
    if (
      (itemId === 'rr-responsibilities' || itemId === 'my-checklist') &&
      (activePage === 'rr-responsibilities' ||
        activePage === 'rr-monitoring' ||
        activePage === 'rr-templates' ||
        activePage === 'my-responsibilities' ||
        activePage === 'my-checklist')
    ) {
      return true;
    }
    return false;
  }

  const currentNavLabel = (() => {
    if (activePage === 'departments') return 'Departments';
    if (activePage === 'employees') return currentUser?.roleId === 'hod' ? 'Team Members' : 'Employees';
    if (activePage === 'hierarchy') return 'Org Hierarchy';
    if (activePage === 'reports') return 'Reports & Analytics';
    if (activePage === 'audit-logs') return 'System Audit Logs';
    if (activePage === 'notifications') return 'Notifications Center';
    if (activePage === 'md-private') return 'All Tasks / MD Private';
    if (activePage === 'my-tasks') return 'My Tasks';
    if (activePage === 'team-tasks') return 'Task Management';
    if (activePage === 'tasks') return 'All Tasks';
    if (
      activePage === 'rr-templates' ||
      activePage === 'rr-responsibilities' ||
      activePage === 'rr-monitoring' ||
      activePage === 'my-responsibilities' ||
      activePage === 'my-checklist'
    ) {
      return 'Roles & Responsibilities';
    }
    if (activePage === 'my-profile') return 'My Profile';
    if (activePage === 'roles') return 'Roles & Permissions';
    if (activePage === 'settings') return 'Application Settings';
    if (activePage === 'attendance') return 'Attendance Management';
    return navItems.find((n) => n.id === activePage)?.label || 'Dashboard';
  })();

  function handleNavigate(page: string) {
    setActivePage(page as NavPage);
    setMobileMenuOpen(false);
  }

  function handleOpenTaskFromAnywhere(task: TaskItem) {
    setSelectedTask(task);
    if (
      activePage !== 'tasks' &&
      activePage !== 'my-tasks' &&
      activePage !== 'team-tasks' &&
      activePage !== 'md-private'
    ) {
      setActivePage(
        currentUser?.roleId === 'md' || currentUser?.roleId === 'gm' ? 'tasks' : 'my-tasks',
      );
    }
  }

  function handleNavigateFromNotif(n: NotificationItem) {
    if (n.module === 'Tasks') {
      const target = tasks.find((t) => t.id === n.entityId) || null;
      setSelectedTask(target);
      setActivePage(
        currentUser?.roleId === 'md' || currentUser?.roleId === 'gm' ? 'tasks' : 'my-tasks',
      );
    } else if (n.module === 'R&R') {
      setActivePage('my-checklist');
    } else if (n.module === 'Attendance') {
      setActivePage('attendance');
    }
  }

  return (
    <div className="min-h-screen bg-slate-50 flex">
      {/* Desktop Sidebar (260px fixed) */}
      <aside className="hidden lg:flex lg:w-64 lg:flex-col lg:fixed lg:inset-y-0 bg-white border-r border-slate-200">
        <div className="h-16 px-5 border-b border-slate-200 flex items-center justify-between">
          <div>
            <span className="font-display text-lg font-bold tracking-tight text-slate-900">
              VestaOne
            </span>
            <p className="text-[11px] text-slate-500 leading-none mt-0.5">
              Vesta · Coimbatore
            </p>
          </div>
        </div>

        <nav aria-label="Primary sidebar navigation" className="flex-1 overflow-y-auto p-3 space-y-0.5">
          {navItems.map((item) => {
            const Icon = item.icon;
            const active = isNavItemActive(item.id);
            return (
              <button
                key={item.id}
                type="button"
                onClick={() => handleNavigate(item.id)}
                className={`w-full flex items-center justify-between gap-2.5 px-3 py-2 rounded-md text-sm font-medium transition-colors whitespace-nowrap ${
                  active
                    ? 'bg-blue-50 text-blue-800 font-semibold'
                    : 'text-slate-700 hover:bg-slate-100 hover:text-slate-900'
                }`}
              >
                <span className="flex items-center gap-2.5 min-w-0">
                  <Icon
                    className={`w-4 h-4 shrink-0 ${active ? 'text-blue-700' : 'text-slate-500'}`}
                  />
                  <span className="truncate">{item.label}</span>
                </span>
                {item.badge ? (
                  <span className="font-mono text-xs font-semibold text-blue-700 tabular-nums shrink-0">
                    {item.badge}
                  </span>
                ) : null}
              </button>
            );
          })}
        </nav>

        <div className="p-3 border-t border-slate-200">
          <button
            type="button"
            onClick={() => handleNavigate('my-profile')}
            title="View Profile"
            className="flex items-center gap-2.5 px-2 py-2 w-full text-left rounded-md hover:bg-slate-100 transition-colors"
          >
            <div className="w-8 h-8 rounded-md bg-slate-900 text-white font-display text-xs font-semibold flex items-center justify-center shrink-0">
              {getInitials(currentUser.fullName)}
            </div>
            <div className="min-w-0 flex-1">
              <p className="text-xs font-semibold text-slate-900 truncate">
                {currentUser.fullName}
              </p>
              <p className="text-[11px] text-slate-500 truncate">{currentRole?.name} · View Profile</p>
            </div>
          </button>
          <button
            type="button"
            onClick={handleLogout}
            className="mt-1 w-full px-3 py-2 rounded-md text-xs font-medium text-slate-700 hover:bg-slate-100 flex items-center gap-2 transition-colors"
          >
            <LogOut className="w-3.5 h-3.5 text-slate-500" />
            <span>Sign Out / Switch Role</span>
          </button>
        </div>
      </aside>

      {/* Mobile Drawer Navigation */}
      {mobileMenuOpen && (
        <div className="fixed inset-0 z-50 lg:hidden bg-slate-950/40 flex">
          <div className="w-72 bg-white h-full flex flex-col border-r border-slate-200">
            <div className="h-14 px-4 border-b border-slate-200 flex items-center justify-between">
              <span className="font-display text-lg font-bold text-slate-900">VestaOne</span>
              <button type="button" onClick={() => setMobileMenuOpen(false)}>
                <X className="w-5 h-5 text-slate-600" />
              </button>
            </div>
            <nav className="flex-1 overflow-y-auto p-3 space-y-1">
              {navItems.map((item) => {
                const Icon = item.icon;
                const active = isNavItemActive(item.id);
                return (
                  <button
                    key={item.id}
                    type="button"
                    onClick={() => handleNavigate(item.id)}
                    className={`w-full flex items-center justify-between px-3 py-2.5 rounded-md text-sm font-medium ${
                      active ? 'bg-blue-50 text-blue-800 font-semibold' : 'text-slate-700'
                    }`}
                  >
                    <span className="flex items-center gap-2.5">
                      <Icon className="w-4 h-4" />
                      <span>{item.label}</span>
                    </span>
                    {item.badge ? <span className="font-mono text-xs">{item.badge}</span> : null}
                  </button>
                );
              })}
            </nav>
            <div className="p-3 border-t border-slate-200">
              <button
                type="button"
                onClick={handleLogout}
                className="w-full px-3 py-2 text-xs font-semibold text-red-700 hover:bg-red-50 rounded-md text-left"
              >
                Sign Out / Switch Role
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Main Content Shell */}
      <div className="flex-1 lg:pl-64 flex flex-col min-w-0">
        {/* Top Bar Contract: Breadcrumb on left, concise single primary action on right */}
        <header className="h-16 bg-white border-b border-slate-200 px-4 sm:px-6 lg:px-8 flex items-center justify-between gap-4 sticky top-0 z-30">
          <div className="flex items-center gap-3 min-w-0">
            <button
              type="button"
              onClick={() => setMobileMenuOpen(true)}
              aria-label="Open navigation menu"
              className="lg:hidden p-2 rounded-md border border-slate-200 text-slate-700"
            >
              <Menu className="w-4 h-4" />
            </button>
            <div className="flex items-center gap-2 text-sm min-w-0">
              <span className="text-slate-500 hidden sm:inline whitespace-nowrap">VestaOne</span>
              <span aria-hidden="true" className="text-slate-300 hidden sm:inline">
                /
              </span>
              <span className="font-display font-semibold text-slate-900 truncate">
                {currentNavLabel}
              </span>
            </div>
          </div>

          <div className="flex items-center gap-3 shrink-0">
            <button
              type="button"
              onClick={() => handleNavigate('notifications')}
              aria-label="Open notifications"
              className="px-3 py-1.5 rounded-md border border-slate-200 bg-white hover:bg-slate-50 text-xs font-medium text-slate-700 inline-flex items-center gap-1.5 whitespace-nowrap shrink-0"
            >
              <Bell className="w-3.5 h-3.5 text-slate-500" />
              <span className="font-mono tabular-nums">{unreadNotifCount}</span>
            </button>

            {currentUser.roleId !== 'employee' && (
              <button
                type="button"
                onClick={() => {
                  setCreateTaskModalOpen(true);
                  setActivePage(
                    currentUser.roleId === 'md' || currentUser.roleId === 'gm'
                      ? 'tasks'
                      : 'team-tasks',
                  );
                }}
                className="px-3.5 py-2 rounded-md bg-blue-700 hover:bg-blue-800 text-white text-xs font-semibold inline-flex items-center gap-1.5 whitespace-nowrap shrink-0"
              >
                <Plus className="w-3.5 h-3.5" />
                <span>New Task</span>
              </button>
            )}
          </div>
        </header>

        {/* Active Module Viewport */}
        <main className="flex-1 p-4 sm:p-6 lg:p-8 max-w-[1440px] w-full mx-auto">
          {activePage === 'dashboard' && (
            <DashboardView
              summary={dashboard}
              loading={dataLoading}
              currentUser={currentUser}
              employees={employees}
              departments={departments}
              onNavigate={handleNavigate}
              onOpenTask={handleOpenTaskFromAnywhere}
              onOpenCreateTask={() => {
                setCreateTaskModalOpen(true);
                setActivePage(
                  currentUser.roleId === 'md' || currentUser.roleId === 'gm'
                    ? 'tasks'
                    : 'team-tasks',
                );
              }}
            />
          )}

          {(activePage === 'departments' ||
            activePage === 'employees' ||
            activePage === 'hierarchy') && (
            <OrganizationView
              subView={activePage}
              currentUser={currentUser}
              departments={departments}
              employees={employees}
              roles={roles}
              tasks={tasks}
              responsibilities={responsibilities}
              onRefresh={() => loadWorkspaceData(currentUser)}
              onChangeSubView={(v) => setActivePage(v)}
            />
          )}

          {(activePage === 'tasks' ||
            activePage === 'my-tasks' ||
            activePage === 'team-tasks' ||
            activePage === 'md-private') && (
            <TaskManagementView
              scope={
                activePage === 'my-tasks'
                  ? 'my'
                  : activePage === 'team-tasks'
                    ? 'team'
                    : activePage === 'md-private'
                      ? 'md-private'
                      : 'all'
              }
              currentUser={currentUser}
              tasks={tasks}
              departments={departments}
              employees={employees}
              selectedTask={selectedTask}
              createModalOpen={createTaskModalOpen}
              onSelectTask={setSelectedTask}
              onSetCreateModalOpen={setCreateTaskModalOpen}
              onRefresh={() => loadWorkspaceData(currentUser)}
              onChangeScope={(sc) =>
                setActivePage(
                  sc === 'my'
                    ? 'my-tasks'
                    : sc === 'team'
                      ? 'team-tasks'
                      : sc === 'md-private'
                        ? 'md-private'
                        : 'tasks',
                )
              }
            />
          )}

          {(activePage === 'my-checklist' ||
            activePage === 'my-responsibilities' ||
            activePage === 'rr-monitoring' ||
            activePage === 'rr-responsibilities' ||
            activePage === 'rr-templates') && (
            <RRManagementView
              subView={
                activePage === 'rr-monitoring'
                  ? 'monitoring'
                  : activePage === 'rr-responsibilities'
                    ? 'responsibilities'
                    : activePage === 'my-responsibilities'
                      ? 'my-responsibilities'
                      : activePage === 'rr-templates'
                        ? 'templates'
                        : 'my-checklist'
              }
              currentUser={currentUser}
              departments={departments}
              employees={employees}
              templates={rrTemplates}
              responsibilities={responsibilities}
              checklists={checklists}
              onRefresh={() => loadWorkspaceData(currentUser)}
              onChangeSubView={(v) =>
                setActivePage(
                  v === 'monitoring'
                    ? 'rr-monitoring'
                    : v === 'responsibilities'
                      ? 'rr-responsibilities'
                      : v === 'my-responsibilities'
                        ? 'my-responsibilities'
                        : v === 'templates'
                          ? 'rr-templates'
                          : 'my-checklist',
                )
              }
            />
          )}

          {activePage === 'attendance' && (
            <AttendanceView
              currentUser={currentUser}
              employees={employees}
              departments={departments}
              records={attendance}
              onRefresh={() => loadWorkspaceData(currentUser)}
            />
          )}

          {activePage === 'reports' && (
            <ReportsView
              currentUser={currentUser}
              departments={departments}
              employees={employees}
              tasks={tasks}
              checklists={checklists}
              attendance={attendance}
              onBackToDashboard={() => setActivePage('dashboard')}
            />
          )}

          {activePage === 'roles' && (
            <RolesPermissionsView
              roles={roles}
              employees={employees}
              onRefresh={() => loadWorkspaceData(currentUser)}
            />
          )}

          {activePage === 'notifications' && (
            <NotificationsView
              notifications={notifications}
              onRefresh={() => loadWorkspaceData(currentUser)}
              onNavigateFromNotif={handleNavigateFromNotif}
              onBackToDashboard={() => setActivePage('dashboard')}
            />
          )}

          {activePage === 'settings' && settings && (
            <SettingsView
              settings={settings}
              currentUser={currentUser}
              onRefresh={() => loadWorkspaceData(currentUser)}
            />
          )}

          {activePage === 'audit-logs' && (
            <AuditLogsView
              auditLogs={auditLogs}
              employees={employees}
              onBackToDashboard={() => setActivePage('dashboard')}
            />
          )}

          {activePage === 'my-profile' && (
            <section className="vesta-surface p-6 max-w-3xl space-y-6">
              <div className="flex items-center gap-4 pb-4 border-b border-slate-200">
                <div className="w-14 h-14 rounded-md bg-slate-900 text-white font-display text-lg font-bold flex items-center justify-center">
                  {getInitials(currentUser.fullName)}
                </div>
                <div>
                  <h1 className="font-display text-xl font-bold text-slate-900">
                    {currentUser.fullName}
                  </h1>
                  <p className="text-sm text-slate-600">
                    {currentUser.id} · {currentUser.designation} · {currentRole?.name}
                  </p>
                </div>
              </div>

              <div>
                <h2 className="text-xs font-semibold uppercase tracking-wider text-slate-500 mb-3">
                  Employee Details
                </h2>
                <dl className="grid grid-cols-1 sm:grid-cols-2 gap-4 text-sm bg-slate-50 p-4 rounded-lg border border-slate-200">
                  <div>
                    <dt className="text-xs text-slate-500">Department</dt>
                    <dd className="font-medium text-slate-900 mt-0.5">
                      {departments.find((d) => d.id === currentUser.departmentId)?.name ||
                        'Executive Office'}
                    </dd>
                  </div>
                  <div>
                    <dt className="text-xs text-slate-500">Reporting Manager</dt>
                    <dd className="font-medium text-slate-900 mt-0.5">
                      {employees.find((e) => e.id === currentUser.reportingManagerId)?.fullName ||
                        'None'}
                    </dd>
                  </div>
                  <div>
                    <dt className="text-xs text-slate-500">Work Email</dt>
                    <dd className="text-slate-900 mt-0.5">{currentUser.email}</dd>
                  </div>
                  <div>
                    <dt className="text-xs text-slate-500">Mobile Number</dt>
                    <dd className="font-mono text-slate-900 mt-0.5">{currentUser.mobile}</dd>
                  </div>
                  <div>
                    <dt className="text-xs text-slate-500">Joining Date</dt>
                    <dd className="font-mono text-slate-900 mt-0.5">{currentUser.joiningDate}</dd>
                  </div>
                  <div>
                    <dt className="text-xs text-slate-500">Employment Status</dt>
                    <dd className="font-semibold text-emerald-700 mt-0.5">{currentUser.status}</dd>
                  </div>
                </dl>
              </div>

              {/* Module 01 Section 1.3: Assigned Tasks, R&R Responsibilities, Attendance Summary */}
              <div className="grid grid-cols-1 md:grid-cols-3 gap-4 pt-2">
                <div className="p-4 rounded-lg border border-slate-200 bg-white">
                  <p className="text-xs font-medium text-slate-500">Assigned Tasks</p>
                  <p className="font-display text-2xl font-bold text-slate-900 mt-1">
                    {tasks.filter((t) => t.assignedToId === currentUser.id).length}
                  </p>
                  <div className="mt-2 text-xs text-slate-600 space-y-0.5">
                    <p>
                      Completed:{' '}
                      <span className="font-semibold text-emerald-700">
                        {tasks.filter((t) => t.assignedToId === currentUser.id && t.status === 'Completed').length}
                      </span>
                    </p>
                    <p>
                      Active / Pending:{' '}
                      <span className="font-semibold text-blue-700">
                        {tasks.filter((t) => t.assignedToId === currentUser.id && t.status !== 'Completed' && t.status !== 'Cancelled').length}
                      </span>
                    </p>
                  </div>
                </div>

                <div className="p-4 rounded-lg border border-slate-200 bg-white">
                  <p className="text-xs font-medium text-slate-500">R&amp;R Responsibilities</p>
                  <p className="font-display text-2xl font-bold text-slate-900 mt-1">
                    {responsibilities.filter((r) => r.assignedEmployeeId === currentUser.id).length}
                  </p>
                  <div className="mt-2 text-xs text-slate-600 space-y-0.5">
                    <p>
                      Active Checklists:{' '}
                      <span className="font-semibold text-slate-800">
                        {checklists.filter((c) => c.assignedEmployeeId === currentUser.id).length}
                      </span>
                    </p>
                    <p>
                      Completed Checklists:{' '}
                      <span className="font-semibold text-emerald-700">
                        {checklists.filter((c) => c.assignedEmployeeId === currentUser.id && c.status === 'Completed').length}
                      </span>
                    </p>
                  </div>
                </div>

                <div className="p-4 rounded-lg border border-slate-200 bg-white">
                  <p className="text-xs font-medium text-slate-500">Attendance Summary</p>
                  <p className="font-display text-2xl font-bold text-slate-900 mt-1">
                    {attendance.filter((a) => a.employeeId === currentUser.id && a.status === 'Present').length}{' '}
                    <span className="text-xs font-normal text-slate-500">days present</span>
                  </p>
                  <div className="mt-2 text-xs text-slate-600 space-y-0.5">
                    <p>
                      Total Logged:{' '}
                      <span className="font-semibold text-slate-800">
                        {attendance.filter((a) => a.employeeId === currentUser.id).length} records
                      </span>
                    </p>
                    <p>
                      Status Today:{' '}
                      <span className="font-semibold text-emerald-700">
                        {attendance.find((a) => a.employeeId === currentUser.id && a.date === getTodayISTClient())?.status || 'Pending'}
                      </span>
                    </p>
                  </div>
                </div>
              </div>
            </section>
          )}
        </main>
      </div>
    </div>
  );
}
