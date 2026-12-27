import React, { useState } from 'react';
import {
  ArrowLeft,
  Bell,
  Check,
  CheckCheck,
  Download,
  Key,
  Lock,
  Plus,
  Save,
  Shield,
} from 'lucide-react';
import {
  apiFetch,
  downloadCsvReport,
  formatISTDateTime,
  getTodayISTClient,
} from '../lib/api';
import type {
  AttendanceRecord,
  AuditLog,
  ChecklistInstance,
  Department,
  Employee,
  NotificationItem,
  OrganizationSettings,
  PermissionKey,
  RoleDefinition,
  TaskItem,
} from '../types/vesta';

const ALL_PERMISSIONS: { key: PermissionKey; label: string; group: string }[] = [
  { key: 'dashboard:view', label: 'View Role Dashboard', group: 'Dashboard' },
  { key: 'departments:view', label: 'View Departments', group: 'Organization' },
  { key: 'departments:manage', label: 'Manage Departments', group: 'Organization' },
  { key: 'employees:view', label: 'View Employees', group: 'Organization' },
  { key: 'employees:manage', label: 'Manage Employees', group: 'Organization' },
  { key: 'roles:manage', label: 'Manage Roles & Permissions', group: 'Security' },
  { key: 'tasks:view_all', label: 'View Organization Tasks', group: 'Tasks' },
  { key: 'tasks:create', label: 'Create Tasks', group: 'Tasks' },
  { key: 'tasks:assign', label: 'Assign & Reassign Tasks', group: 'Tasks' },
  { key: 'tasks:update', label: 'Update Task Progress', group: 'Tasks' },
  { key: 'tasks:review', label: 'Approve / Reopen Tasks', group: 'Tasks' },
  { key: 'rr:manage', label: 'Manage R&R & Generate Checklists', group: 'R&R' },
  { key: 'rr:complete', label: 'Complete Checklists', group: 'R&R' },
  { key: 'rr:review', label: 'Review Checklists', group: 'R&R' },
  { key: 'rr:monitor', label: 'Monitor Compliance', group: 'R&R' },
  { key: 'attendance:self', label: 'Self Check-In / Check-Out', group: 'Attendance' },
  { key: 'attendance:manage', label: 'Manage & Correct Attendance', group: 'Attendance' },
  { key: 'reports:view', label: 'View Reports & Analytics', group: 'Reports' },
  { key: 'reports:export', label: 'Export CSV Reports', group: 'Reports' },
  { key: 'settings:manage', label: 'Configure App Settings', group: 'Settings' },
  { key: 'audit:view', label: 'View Audit Logs', group: 'Audit' },
];

// ── MODULE 03: ROLES & PERMISSIONS ───────────────────────────────────────────

export const RolesPermissionsView: React.FC<{
  roles: RoleDefinition[];
  employees: Employee[];
  onRefresh: () => Promise<void>;
}> = ({ roles, employees, onRefresh }) => {
  const [selectedRoleId, setSelectedRoleId] = useState(roles[0]?.id || 'md');
  const [newRoleName, setNewRoleName] = useState('');
  const [saving, setSaving] = useState(false);

  const selectedRole = roles.find((r) => r.id === selectedRoleId) || roles[0];

  async function togglePermission(perm: PermissionKey) {
    if (!selectedRole) return;
    setSaving(true);
    const has = selectedRole.permissions.includes(perm);
    const updated = has
      ? selectedRole.permissions.filter((p) => p !== perm)
      : [...selectedRole.permissions, perm];
    await apiFetch(`/api/roles/${selectedRole.id}`, {
      method: 'PATCH',
      body: JSON.stringify({ permissions: updated }),
    });
    await onRefresh();
    setSaving(false);
  }

  async function handleCreateRole(e: React.FormEvent) {
    e.preventDefault();
    if (!newRoleName.trim()) return;
    await apiFetch('/api/roles', {
      method: 'POST',
      body: JSON.stringify({ name: newRoleName.trim(), description: 'Custom organizational role' }),
    });
    setNewRoleName('');
    await onRefresh();
  }

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div>
          <h1 className="font-display text-2xl font-bold text-slate-900">
            Role &amp; Permission Management
          </h1>
          <p className="text-sm text-slate-600 mt-0.5">
            Granular RBAC matrix and backend-enforced MD-private task visibility rules
          </p>
        </div>
        <form onSubmit={handleCreateRole} className="flex items-center gap-2">
          <input
            type="text"
            value={newRoleName}
            onChange={(e) => setNewRoleName(e.target.value)}
            placeholder="New role name..."
            className="px-3 py-1.5 text-sm rounded-md border border-slate-300 bg-white"
          />
          <button
            type="submit"
            className="px-3.5 py-2 rounded-md bg-blue-700 hover:bg-blue-800 text-white text-xs font-semibold inline-flex items-center gap-1.5 whitespace-nowrap"
          >
            <Plus className="w-3.5 h-3.5" />
            <span>Create Role</span>
          </button>
        </form>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
        <aside className="lg:col-span-4 space-y-2">
          {roles.map((r) => {
            const count = employees.filter((e) => e.roleId === r.id).length;
            return (
              <button
                key={r.id}
                type="button"
                onClick={() => setSelectedRoleId(r.id)}
                className={`w-full text-left p-4 rounded-lg border transition-colors ${
                  selectedRole?.id === r.id
                    ? 'bg-white border-blue-600 ring-1 ring-blue-600'
                    : 'bg-white border-slate-200 hover:border-slate-300'
                }`}
              >
                <div className="flex items-center justify-between">
                  <span className="font-display text-sm font-bold text-slate-900">{r.name}</span>
                  <span className="font-mono text-xs text-slate-500">{count} users</span>
                </div>
                <p className="text-xs text-slate-600 mt-1">{r.description}</p>
              </button>
            );
          })}

          <div className="vesta-surface p-4 space-y-2">
            <div className="flex items-center gap-2 text-xs font-semibold text-slate-900">
              <Lock className="w-3.5 h-3.5 text-blue-700" />
              <span>Task Visibility Policy</span>
            </div>
            <p className="text-xs text-slate-600 leading-relaxed">
              General tasks follow Organization-wide, Department-only, or Assigned-users visibility.
              Tasks marked <strong>MD-private</strong> are strictly isolated on the Express backend
              and excluded from GM, HOD, and Employee queries, metrics, and exports.
            </p>
          </div>
        </aside>

        {selectedRole && (
          <section className="lg:col-span-8 vesta-surface overflow-hidden">
            <div className="px-5 py-4 border-b border-slate-200 flex items-center justify-between">
              <div className="flex items-center gap-2">
                <Shield className="w-4 h-4 text-blue-700" />
                <h2 className="font-display text-base font-semibold text-slate-900">
                  Permissions for {selectedRole.name}
                </h2>
              </div>
              <span className="font-mono text-xs text-slate-500">
                {saving ? 'Saving...' : `${selectedRole.permissions.length} active`}
              </span>
            </div>
            <div className="divide-y divide-slate-200">
              {ALL_PERMISSIONS.map((p) => {
                const enabled = selectedRole.permissions.includes(p.key);
                return (
                  <label
                    key={p.key}
                    className="px-5 py-3 flex items-center justify-between gap-4 hover:bg-slate-50 cursor-pointer"
                  >
                    <div>
                      <span className="text-sm font-medium text-slate-900">{p.label}</span>
                      <span className="ml-2 text-xs text-slate-500">· {p.group}</span>
                    </div>
                    <input
                      type="checkbox"
                      checked={enabled}
                      onChange={() => togglePermission(p.key)}
                      className="w-4 h-4 rounded border-slate-300 text-blue-700 focus:ring-blue-600"
                    />
                  </label>
                );
              })}
            </div>
          </section>
        )}
      </div>
    </div>
  );
};

// ── MODULE 08: NOTIFICATIONS CENTER ──────────────────────────────────────────

export const NotificationsView: React.FC<{
  notifications: NotificationItem[];
  onRefresh: () => Promise<void>;
  onNavigateFromNotif: (n: NotificationItem) => void;
  onBackToDashboard?: () => void;
}> = ({ notifications, onRefresh, onNavigateFromNotif, onBackToDashboard }) => {
  const [filter, setFilter] = useState<'all' | 'unread'>('all');

  const visible = notifications.filter((n) => (filter === 'unread' ? !n.isRead : true));
  const unreadCount = notifications.filter((n) => !n.isRead).length;

  async function markRead(id: string) {
    await apiFetch(`/api/notifications/${id}/read`, { method: 'PATCH' });
    await onRefresh();
  }

  async function markAllRead() {
    await apiFetch('/api/notifications/read-all', { method: 'POST' });
    await onRefresh();
  }

  return (
    <div className="space-y-6">
      {onBackToDashboard && (
        <button
          type="button"
          onClick={onBackToDashboard}
          className="px-3 py-1.5 rounded-md border border-slate-300 bg-white hover:bg-slate-50 text-xs font-semibold text-slate-700 inline-flex items-center gap-1.5 transition-colors"
        >
          <ArrowLeft className="w-3.5 h-3.5" />
          <span>Back to Dashboard</span>
        </button>
      )}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div>
          <h1 className="font-display text-2xl font-bold text-slate-900">Notifications Center</h1>
          <p className="text-sm text-slate-600 mt-0.5">
            Backend-generated operational alerts across Tasks, R&amp;R Checklists, and Attendance
          </p>
        </div>
        <div className="flex items-center gap-3">
          <div className="flex items-center gap-1 p-1 bg-slate-100 rounded-lg border border-slate-200">
            <button
              type="button"
              onClick={() => setFilter('all')}
              className={`px-3 py-1.5 text-xs font-medium rounded-md ${
                filter === 'all' ? 'bg-white text-slate-900 shadow-sm' : 'text-slate-600'
              }`}
            >
              All ({notifications.length})
            </button>
            <button
              type="button"
              onClick={() => setFilter('unread')}
              className={`px-3 py-1.5 text-xs font-medium rounded-md ${
                filter === 'unread' ? 'bg-white text-slate-900 shadow-sm' : 'text-slate-600'
              }`}
            >
              Unread ({unreadCount})
            </button>
          </div>
          <button
            type="button"
            disabled={unreadCount === 0}
            onClick={markAllRead}
            className="px-3.5 py-2 rounded-md border border-slate-300 bg-white hover:bg-slate-50 disabled:opacity-50 text-xs font-semibold text-slate-800 inline-flex items-center gap-1.5 whitespace-nowrap"
          >
            <CheckCheck className="w-3.5 h-3.5" />
            <span>Mark All Read</span>
          </button>
        </div>
      </div>

      <section className="vesta-surface divide-y divide-slate-200">
        {visible.length === 0 ? (
          <div className="p-10 text-center text-sm text-slate-500">
            <Bell className="w-6 h-6 text-slate-400 mx-auto mb-2" />
            No notifications to display.
          </div>
        ) : (
          visible.map((n) => (
            <div
              key={n.id}
              className={`p-4 flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3 ${
                n.isRead ? 'bg-white' : 'bg-blue-50/40'
              }`}
            >
              <button
                type="button"
                onClick={() => {
                  if (!n.isRead) void markRead(n.id);
                  onNavigateFromNotif(n);
                }}
                className="text-left min-w-0 flex-1"
              >
                <div className="flex items-center gap-2 text-xs text-slate-500">
                  <span className="font-semibold text-blue-700">{n.module}</span>
                  <span aria-hidden="true">·</span>
                  <span className="font-mono">{formatISTDateTime(n.createdAt)}</span>
                  {!n.isRead && (
                    <>
                      <span aria-hidden="true">·</span>
                      <span className="font-semibold text-slate-900">Unread</span>
                    </>
                  )}
                </div>
                <p className="text-sm font-semibold text-slate-900 mt-1">{n.title}</p>
                <p className="text-xs text-slate-600 mt-0.5">{n.description}</p>
              </button>
              {!n.isRead && (
                <button
                  type="button"
                  onClick={() => markRead(n.id)}
                  className="px-3 py-1.5 rounded border border-slate-300 bg-white hover:bg-slate-50 text-xs font-medium text-slate-700 inline-flex items-center gap-1 shrink-0 self-start sm:self-center"
                >
                  <Check className="w-3.5 h-3.5" />
                  <span>Mark Read</span>
                </button>
              )}
            </div>
          ))
        )}
      </section>
    </div>
  );
};

// ── MODULE 09: REPORTS & ANALYTICS ───────────────────────────────────────────

export const ReportsView: React.FC<{
  currentUser: Employee;
  departments: Department[];
  employees: Employee[];
  tasks: TaskItem[];
  checklists: ChecklistInstance[];
  attendance: AttendanceRecord[];
  onBackToDashboard?: () => void;
}> = ({
  currentUser,
  departments,
  employees,
  tasks,
  checklists,
  attendance,
  onBackToDashboard,
}) => {
  const [reportTab, setReportTab] = useState<'performance' | 'tasks' | 'rr' | 'attendance'>(
    'performance',
  );
  const [deptFilter, setDeptFilter] = useState('all');
  const today = getTodayISTClient();

  const scopedDepts =
    currentUser.roleId === 'hod'
      ? departments.filter((d) => d.id === currentUser.departmentId)
      : departments.filter((d) => deptFilter === 'all' || d.id === deptFilter);

  const getEmpName = (id: string) => employees.find((e) => e.id === id)?.fullName || id;

  return (
    <div className="space-y-6">
      {onBackToDashboard && (
        <button
          type="button"
          onClick={onBackToDashboard}
          className="px-3 py-1.5 rounded-md border border-slate-300 bg-white hover:bg-slate-50 text-xs font-semibold text-slate-700 inline-flex items-center gap-1.5 transition-colors"
        >
          <ArrowLeft className="w-3.5 h-3.5" />
          <span>Back to Dashboard</span>
        </button>
      )}
      <div className="flex flex-col lg:flex-row lg:items-center lg:justify-between gap-4">
        <div>
          <h1 className="font-display text-2xl font-bold text-slate-900">
            Reports &amp; Operational Analytics
          </h1>
          <p className="text-sm text-slate-600 mt-0.5">
            Calculated dynamically from live VestaOne database records · Respects MD-private isolation
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <button
            type="button"
            onClick={() => downloadCsvReport('tasks')}
            className="px-3 py-2 rounded-md border border-slate-300 bg-white hover:bg-slate-50 text-xs font-semibold text-slate-800 inline-flex items-center gap-1.5 whitespace-nowrap"
          >
            <Download className="w-3.5 h-3.5" />
            <span>Export Tasks CSV</span>
          </button>
          <button
            type="button"
            onClick={() => downloadCsvReport('rr')}
            className="px-3 py-2 rounded-md border border-slate-300 bg-white hover:bg-slate-50 text-xs font-semibold text-slate-800 inline-flex items-center gap-1.5 whitespace-nowrap"
          >
            <Download className="w-3.5 h-3.5" />
            <span>Export R&amp;R CSV</span>
          </button>
          <button
            type="button"
            onClick={() => downloadCsvReport('attendance')}
            className="px-3 py-2 rounded-md border border-slate-300 bg-white hover:bg-slate-50 text-xs font-semibold text-slate-800 inline-flex items-center gap-1.5 whitespace-nowrap"
          >
            <Download className="w-3.5 h-3.5" />
            <span>Export Attendance CSV</span>
          </button>
        </div>
      </div>

      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="flex items-center gap-1 p-1 bg-slate-100 rounded-lg border border-slate-200">
          {(
            [
              { id: 'performance', label: 'Department Performance' },
              { id: 'tasks', label: 'Task Reports' },
              { id: 'rr', label: 'R&R Compliance' },
              { id: 'attendance', label: 'Attendance Summary' },
            ] as const
          ).map((t) => (
            <button
              key={t.id}
              type="button"
              onClick={() => setReportTab(t.id)}
              className={`px-3 py-1.5 text-xs font-medium rounded-md whitespace-nowrap ${
                reportTab === t.id ? 'bg-white text-slate-900 shadow-sm' : 'text-slate-600'
              }`}
            >
              {t.label}
            </button>
          ))}
        </div>

        {currentUser.roleId !== 'hod' && (
          <select
            value={deptFilter}
            onChange={(e) => setDeptFilter(e.target.value)}
            aria-label="Filter report by department"
            className="px-3 py-1.5 text-sm rounded-md border border-slate-300 bg-white"
          >
            <option value="all">All Departments</option>
            {departments.map((d) => (
              <option key={d.id} value={d.id}>
                {d.name}
              </option>
            ))}
          </select>
        )}
      </div>

      {reportTab === 'performance' && (
        <section className="vesta-surface overflow-hidden">
          <div className="overflow-x-auto">
            <table className="vesta-table">
              <thead>
                <tr>
                  <th>Department</th>
                  <th>HOD</th>
                  <th className="text-right">Tasks Total</th>
                  <th className="text-right">Task Completion %</th>
                  <th className="text-right">Overdue Tasks</th>
                  <th className="text-right">R&amp;R Compliance %</th>
                  <th className="text-right">Present Today</th>
                </tr>
              </thead>
              <tbody>
                {scopedDepts.map((dept) => {
                  const dTasks = tasks.filter((t) => t.departmentId === dept.id);
                  const dDone = dTasks.filter((t) => t.status === 'Completed').length;
                  const dOver = dTasks.filter(
                    (t) => t.status !== 'Completed' && t.status !== 'Cancelled' && t.dueDate < today,
                  ).length;
                  const taskPct = dTasks.length ? Math.round((dDone / dTasks.length) * 100) : 0;

                  const dChecks = checklists.filter((c) => c.departmentId === dept.id);
                  const cTotal = dChecks.reduce((s, c) => s + c.items.length, 0);
                  const cDone = dChecks.reduce(
                    (s, c) => s + c.items.filter((i) => i.completed).length,
                    0,
                  );
                  const rrPct = cTotal ? Math.round((cDone / cTotal) * 100) : 0;

                  const dEmps = employees.filter(
                    (e) => e.departmentId === dept.id && e.status === 'Active',
                  );
                  const dPres = attendance.filter(
                    (a) =>
                      a.departmentId === dept.id && a.date === today && a.status === 'Present',
                  ).length;

                  return (
                    <tr key={dept.id}>
                      <td className="font-semibold text-slate-900">{dept.name}</td>
                      <td className="text-slate-700">
                        {dept.headEmployeeId ? getEmpName(dept.headEmployeeId) : '—'}
                      </td>
                      <td className="text-right font-mono tabular-nums">{dTasks.length}</td>
                      <td className="text-right font-mono tabular-nums font-semibold text-blue-700">
                        {taskPct}%
                      </td>
                      <td className="text-right font-mono tabular-nums text-red-700">{dOver}</td>
                      <td className="text-right font-mono tabular-nums font-semibold text-emerald-700">
                        {rrPct}%
                      </td>
                      <td className="text-right font-mono tabular-nums">
                        {dPres}/{dEmps.length}
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </section>
      )}

      {reportTab === 'tasks' && (
        <section className="vesta-surface overflow-hidden">
          <div className="overflow-x-auto">
            <table className="vesta-table">
              <thead>
                <tr>
                  <th>Employee</th>
                  <th>Department</th>
                  <th className="text-right">Assigned</th>
                  <th className="text-right">Completed</th>
                  <th className="text-right">In Progress</th>
                  <th className="text-right">Overdue</th>
                </tr>
              </thead>
              <tbody>
                {employees
                  .filter((e) => deptFilter === 'all' || e.departmentId === deptFilter)
                  .map((emp) => {
                    const eTasks = tasks.filter((t) => t.assignedToId === emp.id);
                    const done = eTasks.filter((t) => t.status === 'Completed').length;
                    const over = eTasks.filter(
                      (t) => t.status !== 'Completed' && t.status !== 'Cancelled' && t.dueDate < today,
                    ).length;
                    const active = eTasks.filter(
                      (t) => t.status !== 'Completed' && t.status !== 'Cancelled',
                    ).length;
                    const deptName =
                      departments.find((d) => d.id === emp.departmentId)?.name || 'Executive';
                    return (
                      <tr key={emp.id}>
                        <td className="font-semibold text-slate-900">{emp.fullName}</td>
                        <td className="text-slate-700">{deptName}</td>
                        <td className="text-right font-mono tabular-nums">{eTasks.length}</td>
                        <td className="text-right font-mono tabular-nums text-emerald-700">{done}</td>
                        <td className="text-right font-mono tabular-nums">{active}</td>
                        <td className="text-right font-mono tabular-nums text-red-700">{over}</td>
                      </tr>
                    );
                  })}
              </tbody>
            </table>
          </div>
        </section>
      )}

      {reportTab === 'rr' && (
        <section className="vesta-surface overflow-hidden">
          <div className="overflow-x-auto">
            <table className="vesta-table">
              <thead>
                <tr>
                  <th>Checklist ID</th>
                  <th>Responsibility</th>
                  <th>Employee</th>
                  <th>Frequency</th>
                  <th>Period</th>
                  <th className="text-right">Compliance %</th>
                  <th>Status</th>
                </tr>
              </thead>
              <tbody>
                {checklists
                  .filter((c) => deptFilter === 'all' || c.departmentId === deptFilter)
                  .map((c) => {
                    const done = c.items.filter((i) => i.completed).length;
                    const pct = c.items.length ? Math.round((done / c.items.length) * 100) : 0;
                    return (
                      <tr key={c.id}>
                        <td className="font-mono text-xs font-semibold">{c.id}</td>
                        <td className="font-semibold text-slate-900">{c.title}</td>
                        <td className="text-slate-700">{getEmpName(c.assignedEmployeeId)}</td>
                        <td>{c.frequency}</td>
                        <td className="font-mono text-xs">{c.periodKey}</td>
                        <td className="text-right font-mono tabular-nums font-semibold">{pct}%</td>
                        <td className="text-xs font-semibold">{c.status}</td>
                      </tr>
                    );
                  })}
              </tbody>
            </table>
          </div>
        </section>
      )}

      {reportTab === 'attendance' && (
        <section className="vesta-surface overflow-hidden">
          <div className="overflow-x-auto">
            <table className="vesta-table">
              <thead>
                <tr>
                  <th>Employee</th>
                  <th>Department</th>
                  <th className="text-right">Present Days</th>
                  <th className="text-right">Half Days</th>
                  <th className="text-right">Leave Days</th>
                </tr>
              </thead>
              <tbody>
                {employees
                  .filter((e) => deptFilter === 'all' || e.departmentId === deptFilter)
                  .map((emp) => {
                    const recs = attendance.filter((a) => a.employeeId === emp.id);
                    const present = recs.filter((a) => a.status === 'Present').length;
                    const half = recs.filter((a) => a.status === 'Half Day').length;
                    const leave = recs.filter((a) => a.status === 'On Leave').length;
                    const deptName =
                      departments.find((d) => d.id === emp.departmentId)?.name || 'Executive';
                    return (
                      <tr key={emp.id}>
                        <td className="font-semibold text-slate-900">{emp.fullName}</td>
                        <td className="text-slate-700">{deptName}</td>
                        <td className="text-right font-mono tabular-nums text-emerald-700">{present}</td>
                        <td className="text-right font-mono tabular-nums">{half}</td>
                        <td className="text-right font-mono tabular-nums text-amber-700">{leave}</td>
                      </tr>
                    );
                  })}
              </tbody>
            </table>
          </div>
        </section>
      )}
    </div>
  );
};

// ── MODULE 10: APPLICATION SETTINGS ──────────────────────────────────────────

export const SettingsView: React.FC<{
  settings: OrganizationSettings;
  currentUser?: Employee;
  onRefresh: () => Promise<void>;
}> = ({ settings, currentUser, onRefresh }) => {
  const [form, setForm] = useState<OrganizationSettings>(settings);
  const [savedMsg, setSavedMsg] = useState<string | null>(null);

  async function handleSave(e: React.FormEvent) {
    e.preventDefault();
    setSavedMsg(null);
    await apiFetch('/api/settings', {
      method: 'PATCH',
      body: JSON.stringify(form),
    });
    await onRefresh();
    setSavedMsg('Organization settings saved.');
  }

  return (
    <form onSubmit={handleSave} className="space-y-6 max-w-4xl">
      <div className="flex items-center justify-between gap-4">
        <div>
          <h1 className="font-display text-2xl font-bold text-slate-900">Application Settings</h1>
          <p className="text-sm text-slate-600 mt-0.5">
            Configurable organization defaults, workflow rules, and IST schedule thresholds
          </p>
        </div>
        <button
          type="submit"
          className="px-4 py-2 rounded-md bg-blue-700 hover:bg-blue-800 text-white text-xs font-semibold inline-flex items-center gap-1.5 whitespace-nowrap"
        >
          <Save className="w-3.5 h-3.5" />
          <span>Save Settings</span>
        </button>
      </div>

      {savedMsg && (
        <div className="p-3 rounded-md border border-emerald-200 bg-emerald-50 text-emerald-800 text-sm">
          {savedMsg}
        </div>
      )}

      {/* Organization Secret Code - MD Only */}
      <section className="vesta-surface p-5 space-y-4 border-l-4 border-l-blue-700 bg-gradient-to-r from-blue-50/20 to-white">
        <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-2">
          <div className="flex items-center gap-2">
            <Key className="w-4 h-4 text-blue-700" />
            <h2 className="font-display text-base font-semibold text-slate-900">
              Organization Secret Code (Access Key)
            </h2>
          </div>
          <span className="text-xs font-semibold px-2.5 py-0.5 rounded-full bg-blue-100 text-blue-800 border border-blue-200 self-start">
            MD Exclusive Authority
          </span>
        </div>
        <p className="text-xs text-slate-600 leading-relaxed">
          Required by non-MD personnel (General Manager, Department Heads, Site Engineers, and Staff) to log into VestaOne.
          Only the Managing Director (MD) has permission to view, rotate, or modify this organization secret key.
        </p>

        <div className="max-w-md space-y-2">
          <label className="block text-xs font-semibold text-slate-700">Active Secret Code</label>
          <div className="flex items-center gap-2">
            <input
              type="text"
              disabled={currentUser?.roleId !== 'md'}
              value={form.orgSecretCode || ''}
              onChange={(e) => setForm({ ...form, orgSecretCode: e.target.value.toUpperCase() })}
              placeholder="e.g. VESTA-2026"
              className="flex-1 px-3.5 py-2 text-sm font-mono tracking-wider font-bold rounded-md border border-slate-300 bg-white text-slate-900 disabled:bg-slate-100 uppercase focus:ring-2 focus:ring-blue-600 focus:outline-none"
            />
            {currentUser?.roleId === 'md' && (
              <button
                type="button"
                onClick={() => {
                  const randomCode = 'VESTA-' + Math.random().toString(36).substring(2, 6).toUpperCase();
                  setForm({ ...form, orgSecretCode: randomCode });
                }}
                className="px-3.5 py-2 text-xs font-semibold rounded-md border border-slate-300 bg-white hover:bg-slate-50 text-slate-700 whitespace-nowrap"
              >
                Generate Key
              </button>
            )}
          </div>
          {currentUser?.roleId !== 'md' ? (
            <p className="text-[11px] text-amber-700 font-medium">
              Protected credential. Only the Managing Director can modify this organization key.
            </p>
          ) : (
            <p className="text-[11px] text-slate-500">
              Save settings to enforce this key for all future non-MD user sign-ins.
            </p>
          )}
        </div>
      </section>

      <section className="vesta-surface p-5 space-y-4">
        <h2 className="font-display text-base font-semibold text-slate-900">General Settings</h2>
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
          <div>
            <label className="block text-xs font-medium text-slate-700 mb-1">Organization Name</label>
            <input
              value={form.orgName}
              onChange={(e) => setForm({ ...form, orgName: e.target.value })}
              className="w-full px-3 py-2 text-sm rounded border border-slate-300"
            />
          </div>
          <div>
            <label className="block text-xs font-medium text-slate-700 mb-1">Location</label>
            <input
              value={form.location}
              onChange={(e) => setForm({ ...form, location: e.target.value })}
              className="w-full px-3 py-2 text-sm rounded border border-slate-300"
            />
          </div>
          <div>
            <label className="block text-xs font-medium text-slate-700 mb-1">Timezone</label>
            <input
              value={form.timezone}
              onChange={(e) => setForm({ ...form, timezone: e.target.value })}
              className="w-full px-3 py-2 text-sm rounded border border-slate-300 font-mono"
            />
          </div>
          <div>
            <label className="block text-xs font-medium text-slate-700 mb-1">Contact Email</label>
            <input
              value={form.contactEmail}
              onChange={(e) => setForm({ ...form, contactEmail: e.target.value })}
              className="w-full px-3 py-2 text-sm rounded border border-slate-300"
            />
          </div>
        </div>
      </section>

      <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
        <section className="vesta-surface p-5 space-y-3">
          <h2 className="font-display text-sm font-semibold text-slate-900">Task Rules</h2>
          <label className="flex items-center gap-2 text-xs text-slate-700 cursor-pointer">
            <input
              type="checkbox"
              checked={form.taskDefaults.requireReview}
              onChange={(e) =>
                setForm({
                  ...form,
                  taskDefaults: { ...form.taskDefaults, requireReview: e.target.checked },
                })
              }
              className="w-4 h-4"
            />
            <span>Require manager review before completion</span>
          </label>
          <label className="flex items-center gap-2 text-xs text-slate-700 cursor-pointer">
            <input
              type="checkbox"
              checked={form.taskDefaults.autoEscalateOverdueToGM}
              onChange={(e) =>
                setForm({
                  ...form,
                  taskDefaults: { ...form.taskDefaults, autoEscalateOverdueToGM: e.target.checked },
                })
              }
              className="w-4 h-4"
            />
            <span>Escalate overdue tasks to GM</span>
          </label>
        </section>

        <section className="vesta-surface p-5 space-y-3">
          <h2 className="font-display text-sm font-semibold text-slate-900">R&amp;R Schedule</h2>
          <div>
            <label className="block text-xs text-slate-600 mb-1">Daily Cutoff (IST)</label>
            <input
              type="time"
              value={form.rrDefaults.cutoffTime}
              onChange={(e) =>
                setForm({
                  ...form,
                  rrDefaults: { ...form.rrDefaults, cutoffTime: e.target.value },
                })
              }
              className="w-full px-2.5 py-1.5 text-sm rounded border border-slate-300 font-mono"
            />
          </div>
          <label className="flex items-center gap-2 text-xs text-slate-700 cursor-pointer">
            <input
              type="checkbox"
              checked={form.rrDefaults.requireManagerReview}
              onChange={(e) =>
                setForm({
                  ...form,
                  rrDefaults: { ...form.rrDefaults, requireManagerReview: e.target.checked },
                })
              }
              className="w-4 h-4"
            />
            <span>Require HOD review on completion</span>
          </label>
        </section>

        <section className="vesta-surface p-5 space-y-3">
          <h2 className="font-display text-sm font-semibold text-slate-900">Attendance Hours</h2>
          <div className="grid grid-cols-2 gap-2">
            <div>
              <label className="block text-xs text-slate-600 mb-1">Start</label>
              <input
                type="time"
                value={form.attendanceDefaults.workStartTime}
                onChange={(e) =>
                  setForm({
                    ...form,
                    attendanceDefaults: { ...form.attendanceDefaults, workStartTime: e.target.value },
                  })
                }
                className="w-full px-2 py-1.5 text-xs rounded border border-slate-300 font-mono"
              />
            </div>
            <div>
              <label className="block text-xs text-slate-600 mb-1">End</label>
              <input
                type="time"
                value={form.attendanceDefaults.workEndTime}
                onChange={(e) =>
                  setForm({
                    ...form,
                    attendanceDefaults: { ...form.attendanceDefaults, workEndTime: e.target.value },
                  })
                }
                className="w-full px-2 py-1.5 text-xs rounded border border-slate-300 font-mono"
              />
            </div>
          </div>
          <p className="text-xs text-slate-500">
            Weekly Off: {form.attendanceDefaults.weeklyOffDay}
          </p>
        </section>
      </div>
    </form>
  );
};

// ── MODULE 11: AUDIT LOGS ────────────────────────────────────────────────────

export const AuditLogsView: React.FC<{
  auditLogs: AuditLog[];
  employees: Employee[];
  onBackToDashboard?: () => void;
}> = ({ auditLogs, employees, onBackToDashboard }) => {
  const getEmpName = (id: string) => employees.find((e) => e.id === id)?.fullName || id;

  return (
    <div className="space-y-6">
      {onBackToDashboard && (
        <button
          type="button"
          onClick={onBackToDashboard}
          className="px-3 py-1.5 rounded-md border border-slate-300 bg-white hover:bg-slate-50 text-xs font-semibold text-slate-700 inline-flex items-center gap-1.5 transition-colors"
        >
          <ArrowLeft className="w-3.5 h-3.5" />
          <span>Back to Dashboard</span>
        </button>
      )}
      <div>
        <h1 className="font-display text-2xl font-bold text-slate-900">System Audit Logs</h1>
        <p className="text-sm text-slate-600 mt-0.5">
          Immutable chronological record of organizational, task, R&amp;R, and attendance changes
        </p>
      </div>

      <section className="vesta-surface overflow-hidden">
        <div className="overflow-x-auto">
          <table className="vesta-table">
            <thead>
              <tr>
                <th>Audit ID</th>
                <th>Timestamp (IST)</th>
                <th>Actor</th>
                <th>Action</th>
                <th>Entity</th>
                <th>Previous Value</th>
                <th>New Value</th>
              </tr>
            </thead>
            <tbody>
              {auditLogs.map((log) => (
                <tr key={log.id}>
                  <td className="font-mono text-xs font-semibold text-slate-700">{log.id}</td>
                  <td className="font-mono text-xs text-slate-600 whitespace-nowrap">
                    {formatISTDateTime(log.timestamp)}
                  </td>
                  <td className="text-slate-900 font-medium whitespace-nowrap">
                    {getEmpName(log.userId)}
                  </td>
                  <td className="font-semibold text-slate-900">{log.action}</td>
                  <td className="font-mono text-xs text-slate-700">
                    {log.entityType} / {log.entityId}
                  </td>
                  <td className="text-xs text-slate-500">{log.previousValue || '—'}</td>
                  <td className="text-xs text-slate-800">{log.newValue || '—'}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </section>
    </div>
  );
};
