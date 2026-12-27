import React from 'react';
import {
  AlertTriangle,
  ArrowUpRight,
  CheckCircle2,
  Clock,
  Lock,
  Plus,
} from 'lucide-react';
import { formatISTDateTime } from '../lib/api';
import type { DashboardSummary, Department, Employee, TaskItem } from '../types/vesta';

interface DashboardViewProps {
  summary: DashboardSummary | null;
  loading: boolean;
  currentUser: Employee;
  employees: Employee[];
  departments: Department[];
  onNavigate: (page: string) => void;
  onOpenTask: (task: TaskItem) => void;
  onOpenCreateTask: () => void;
}

export const DashboardView: React.FC<DashboardViewProps> = ({
  summary,
  loading,
  currentUser,
  employees,
  departments,
  onNavigate,
  onOpenTask,
  onOpenCreateTask,
}) => {
  if (loading || !summary) {
    return (
      <div className="space-y-6">
        <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
          {Array.from({ length: 4 }).map((_, i) => (
            <div key={i} className="vesta-surface p-4 h-24 animate-pulse bg-slate-100" />
          ))}
        </div>
        <div className="vesta-surface p-6 h-64 animate-pulse bg-slate-100" />
      </div>
    );
  }

  const getEmpName = (id: string) => employees.find((e) => e.id === id)?.fullName || id;
  const getDeptName = (id: string) => departments.find((d) => d.id === id)?.name || 'Executive';

  const roleHeading =
    currentUser.roleId === 'md'
      ? 'Managing Director Executive Dashboard'
      : currentUser.roleId === 'gm'
        ? 'General Manager Operations Dashboard'
        : currentUser.roleId === 'hod'
          ? `${getDeptName(currentUser.departmentId || '')} Department Dashboard`
          : 'My Operational Workspace';

  const canCreateTask = currentUser.roleId !== 'employee';

  return (
    <div className="space-y-6">
      {/* Header Row */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div>
          <h1 className="font-display text-2xl font-bold text-slate-900">{roleHeading}</h1>
          <p className="text-sm text-slate-600 mt-0.5">
            {currentUser.fullName} · {currentUser.designation} · Live database metrics (Asia/Kolkata)
          </p>
        </div>
        <div className="flex items-center gap-3 shrink-0">
          {canCreateTask && (
            <button
              type="button"
              onClick={onOpenCreateTask}
              className="px-4 py-2 rounded-md bg-blue-700 hover:bg-blue-800 text-white text-sm font-semibold inline-flex items-center gap-2 transition-colors whitespace-nowrap shrink-0"
            >
              <Plus className="w-4 h-4" />
              <span>Create Task</span>
            </button>
          )}
          <button
            type="button"
            onClick={() => onNavigate(currentUser.roleId === 'employee' ? 'my-checklist' : 'rr-monitoring')}
            className="px-4 py-2 rounded-md border border-slate-300 bg-white hover:bg-slate-50 text-slate-800 text-sm font-medium inline-flex items-center gap-1.5 transition-colors whitespace-nowrap shrink-0"
          >
            <span>{currentUser.roleId === 'employee' ? 'Open My Checklist' : 'R&R Compliance'}</span>
            <ArrowUpRight className="w-4 h-4 text-slate-500" />
          </button>
        </div>
      </div>

      {/* Role-Specific Summary Cards Grid */}
      <section aria-label="Key performance summary" className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-4 xl:grid-cols-7 gap-3">
        {summary.cards.map((card) => {
          const valueColor =
            card.tone === 'danger'
              ? 'text-red-700'
              : card.tone === 'success'
                ? 'text-emerald-700'
                : card.tone === 'warning'
                  ? 'text-amber-700'
                  : 'text-slate-900';
          return (
            <article key={card.label} className="vesta-surface p-4 flex flex-col justify-between">
              <p className="text-xs font-medium text-slate-600">{card.label}</p>
              <p className={`font-display text-2xl font-bold mt-2 tabular-nums ${valueColor}`}>
                {card.value}
              </p>
              <p className="text-xs text-slate-500 mt-1 truncate">{card.subtext}</p>
            </article>
          );
        })}
      </section>

      {/* Department Performance Table (MD, GM, HOD) */}
      {currentUser.roleId !== 'employee' && (
        <section className="vesta-surface overflow-hidden">
          <div className="px-5 py-4 border-b border-slate-200 flex items-center justify-between gap-4">
            <div>
              <h2 className="font-display text-base font-semibold text-slate-900">
                Department Performance Matrix
              </h2>
              <p className="text-xs text-slate-500 mt-0.5">
                Live task delivery, R&amp;R checklist completion, and daily attendance across active departments
              </p>
            </div>
            <button
              type="button"
              onClick={() => onNavigate('reports')}
              className="text-xs font-semibold text-blue-700 hover:text-blue-800 whitespace-nowrap shrink-0"
            >
              View Full Reports
            </button>
          </div>
          <div className="overflow-x-auto">
            <table className="vesta-table">
              <thead>
                <tr>
                  <th>Department</th>
                  <th>Department Head (HOD)</th>
                  <th className="text-right">Total Tasks</th>
                  <th className="text-right">Completed</th>
                  <th className="text-right">Pending</th>
                  <th className="text-right">Overdue</th>
                  <th className="text-right">R&amp;R Compliance</th>
                  <th className="text-right">Attendance Today</th>
                </tr>
              </thead>
              <tbody>
                {summary.departmentPerformance.map((row) => (
                  <tr key={row.departmentId}>
                    <td className="font-medium text-slate-900">{row.departmentName}</td>
                    <td className="text-slate-700">{row.managerName}</td>
                    <td className="text-right font-mono tabular-nums text-slate-800">{row.totalTasks}</td>
                    <td className="text-right font-mono tabular-nums text-emerald-700 font-medium">{row.completedTasks}</td>
                    <td className="text-right font-mono tabular-nums text-slate-700">{row.pendingTasks}</td>
                    <td className="text-right font-mono tabular-nums">
                      <span className={row.overdueTasks > 0 ? 'text-red-700 font-semibold' : 'text-slate-500'}>
                        {row.overdueTasks}
                      </span>
                    </td>
                    <td className="text-right font-mono tabular-nums">
                      <span className={row.rrCompletionRate >= 75 ? 'text-emerald-700 font-medium' : 'text-amber-700 font-medium'}>
                        {row.rrCompletionRate}%
                      </span>
                    </td>
                    <td className="text-right font-mono tabular-nums text-slate-800">{row.attendanceRate}%</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      )}

      {/* Two-Column Operations Split: Recent/Overdue Tasks + Attendance & Activity */}
      <div className="grid grid-cols-1 lg:grid-cols-12 gap-6 items-start">
        {/* Recent & Priority Tasks */}
        <section className="lg:col-span-7 vesta-surface overflow-hidden">
          <div className="px-5 py-4 border-b border-slate-200 flex items-center justify-between gap-4">
            <div>
              <h2 className="font-display text-base font-semibold text-slate-900">
                {currentUser.roleId === 'employee' ? 'My Assigned Tasks' : 'Active Task Stream'}
              </h2>
              <p className="text-xs text-slate-500 mt-0.5">
                {currentUser.roleId === 'md'
                  ? 'Includes private MD directives visible only to you'
                  : 'Filtered strictly by organizational visibility rules'}
              </p>
            </div>
            <button
              type="button"
              onClick={() => onNavigate(currentUser.roleId === 'employee' || currentUser.roleId === 'hod' ? 'my-tasks' : 'tasks')}
              className="text-xs font-semibold text-blue-700 hover:text-blue-800 whitespace-nowrap shrink-0"
            >
              Open Task Queue
            </button>
          </div>
          <div className="divide-y divide-slate-200">
            {summary.recentTasks.length === 0 ? (
              <div className="p-8 text-center text-sm text-slate-500">
                No tasks currently assigned in your scope.
              </div>
            ) : (
              summary.recentTasks.map((task) => {
                const isOverdue = summary.overdueTasks.some((o) => o.id === task.id);
                return (
                  <button
                    key={task.id}
                    type="button"
                    onClick={() => onOpenTask(task)}
                    className="w-full text-left px-5 py-3.5 hover:bg-slate-50 transition-colors flex items-start justify-between gap-4"
                  >
                    <div className="min-w-0">
                      <div className="flex items-center gap-2 text-xs text-slate-500">
                        <span className="font-mono font-medium text-slate-700">{task.id}</span>
                        <span aria-hidden="true">·</span>
                        <span>{getDeptName(task.departmentId)}</span>
                        <span aria-hidden="true">·</span>
                        <span>Due {task.dueDate}</span>
                        {task.visibility === 'MD-private' && (
                          <>
                            <span aria-hidden="true">·</span>
                            <span className="inline-flex items-center gap-1 text-slate-800 font-medium">
                              <Lock className="w-3 h-3" /> MD-private
                            </span>
                          </>
                        )}
                      </div>
                      <p className="text-sm font-semibold text-slate-900 mt-1 truncate">
                        {task.title}
                      </p>
                      <p className="text-xs text-slate-600 mt-0.5">
                        Assigned to {getEmpName(task.assignedToId)} · Priority: {task.priority}
                      </p>
                    </div>
                    <div className="shrink-0 text-right">
                      <span
                        className={`text-xs font-semibold inline-flex items-center gap-1 ${
                          isOverdue
                            ? 'text-red-700'
                            : task.status === 'Completed'
                              ? 'text-emerald-700'
                              : task.status === 'Pending Review'
                                ? 'text-amber-700'
                                : 'text-blue-700'
                        }`}
                      >
                        {isOverdue ? (
                          <AlertTriangle className="w-3.5 h-3.5" />
                        ) : task.status === 'Completed' ? (
                          <CheckCircle2 className="w-3.5 h-3.5" />
                        ) : (
                          <Clock className="w-3.5 h-3.5" />
                        )}
                        <span>{isOverdue ? 'Overdue' : task.status}</span>
                      </span>
                    </div>
                  </button>
                );
              })
            )}
          </div>
        </section>

        {/* Attendance Snapshot & Recent Audit Activity */}
        <div className="lg:col-span-5 space-y-6">
          <section className="vesta-surface p-5">
            <div className="flex items-center justify-between mb-4">
              <h2 className="font-display text-base font-semibold text-slate-900">
                Today&apos;s Attendance Overview
              </h2>
              <button
                type="button"
                onClick={() => onNavigate('attendance')}
                className="text-xs font-semibold text-blue-700 hover:text-blue-800 whitespace-nowrap"
              >
                Manage Attendance
              </button>
            </div>
            <div className="grid grid-cols-2 sm:grid-cols-4 gap-3 text-center">
              <div className="p-3 rounded-md bg-slate-50 border border-slate-200">
                <p className="text-xs text-slate-600">Present</p>
                <p className="font-mono text-lg font-bold text-emerald-700 tabular-nums mt-0.5">
                  {summary.attendanceSummary.present}
                </p>
              </div>
              <div className="p-3 rounded-md bg-slate-50 border border-slate-200">
                <p className="text-xs text-slate-600">On Leave</p>
                <p className="font-mono text-lg font-bold text-amber-700 tabular-nums mt-0.5">
                  {summary.attendanceSummary.onLeave}
                </p>
              </div>
              <div className="p-3 rounded-md bg-slate-50 border border-slate-200">
                <p className="text-xs text-slate-600">Half Day</p>
                <p className="font-mono text-lg font-bold text-slate-800 tabular-nums mt-0.5">
                  {summary.attendanceSummary.halfDay}
                </p>
              </div>
              <div className="p-3 rounded-md bg-slate-50 border border-slate-200">
                <p className="text-xs text-slate-600">Pending / Out</p>
                <p className="font-mono text-lg font-bold text-slate-700 tabular-nums mt-0.5">
                  {summary.attendanceSummary.absent}
                </p>
              </div>
            </div>
          </section>

          <section className="vesta-surface overflow-hidden">
            <div className="px-5 py-3.5 border-b border-slate-200 flex items-center justify-between">
              <h2 className="font-display text-base font-semibold text-slate-900">
                Recent Organizational Activity
              </h2>
              {currentUser.roleId === 'md' && (
                <button
                  type="button"
                  onClick={() => onNavigate('audit-logs')}
                  className="text-xs font-semibold text-blue-700 hover:text-blue-800 whitespace-nowrap"
                >
                  Audit Trail
                </button>
              )}
            </div>
            <div className="divide-y divide-slate-200">
              {summary.recentActivity.slice(0, 5).map((log) => (
                <div key={log.id} className="px-5 py-3 text-xs">
                  <div className="flex items-center justify-between gap-2">
                    <span className="font-semibold text-slate-900">{log.action}</span>
                    <span className="font-mono text-slate-500 shrink-0">
                      {formatISTDateTime(log.timestamp)}
                    </span>
                  </div>
                  <p className="text-slate-600 mt-0.5">
                    {getEmpName(log.userId)} · {log.entityType} {log.entityId}
                    {log.newValue ? ` · ${log.newValue}` : ''}
                  </p>
                </div>
              ))}
            </div>
          </section>
        </div>
      </div>
    </div>
  );
};
