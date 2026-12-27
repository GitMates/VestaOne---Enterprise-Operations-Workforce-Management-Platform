import React, { useMemo, useState } from 'react';
import {
  AlertTriangle,
  CheckSquare,
  Lock,
  MessageSquare,
  Paperclip,
  Plus,
  Search,
  Square,
  X,
} from 'lucide-react';
import { apiFetch, formatISTDateTime, getTodayISTClient } from '../lib/api';
import type {
  Department,
  Employee,
  TaskItem,
  TaskPriority,
  TaskStatus,
  TaskVisibility,
} from '../types/vesta';

interface TaskManagementViewProps {
  scope: 'all' | 'my' | 'team' | 'md-private';
  currentUser: Employee;
  tasks: TaskItem[];
  departments: Department[];
  employees: Employee[];
  selectedTask: TaskItem | null;
  createModalOpen: boolean;
  onSelectTask: (task: TaskItem | null) => void;
  onSetCreateModalOpen: (open: boolean) => void;
  onRefresh: () => Promise<void>;
  onChangeScope: (scope: 'all' | 'my' | 'team' | 'md-private') => void;
}

const ALL_STATUSES: TaskStatus[] = [
  'Assigned',
  'Acknowledged',
  'In Progress',
  'Pending Review',
  'Completed',
  'Reopened',
  'Cancelled',
];

export const TaskManagementView: React.FC<TaskManagementViewProps> = ({
  scope,
  currentUser,
  tasks,
  departments,
  employees,
  selectedTask,
  createModalOpen,
  onSelectTask,
  onSetCreateModalOpen,
  onRefresh,
  onChangeScope,
}) => {
  const [search, setSearch] = useState('');
  const [deptFilter, setDeptFilter] = useState('all');
  const [assigneeFilter, setAssigneeFilter] = useState('all');
  const [statusFilter, setStatusFilter] = useState('all');
  const [priorityFilter, setPriorityFilter] = useState('all');
  const [overdueOnly, setOverdueOnly] = useState(false);

  // Task detail interactions
  const [commentText, setCommentText] = useState('');
  const [attachmentName, setAttachmentName] = useState('');
  const [detailError, setDetailError] = useState<string | null>(null);

  // Create task form
  const today = getTodayISTClient();
  const [form, setForm] = useState({
    title: '',
    description: '',
    departmentId: currentUser.departmentId || departments[0]?.id || 'dept-proj',
    assignedToId: currentUser.id,
    priority: 'Medium' as TaskPriority,
    startDate: today,
    dueDate: today,
    visibility: 'Organization-wide' as TaskVisibility,
    projectReference: 'Vesta Prakriti Phase II',
    remarks: '',
    checklistRaw: '',
  })

  const [createError, setCreateError] = useState<string | null>(null);

  const canCreate = currentUser.roleId !== 'employee';
  const getEmpName = (id: string) => employees.find((e) => e.id === id)?.fullName || id;
  const getDeptName = (id: string) => departments.find((d) => d.id === id)?.name || 'General';

  const filteredTasks = useMemo(() => {
    return tasks.filter((t) => {
      if (scope === 'my' && t.assignedToId !== currentUser.id) return false;
      if (scope === 'team' && t.departmentId !== currentUser.departmentId) return false;
      if (scope === 'md-private' && t.visibility !== 'MD-private') return false;
      if (deptFilter !== 'all' && t.departmentId !== deptFilter) return false;
      if (assigneeFilter !== 'all' && t.assignedToId !== assigneeFilter) return false;
      if (statusFilter !== 'all' && t.status !== statusFilter) return false;
      if (priorityFilter !== 'all' && t.priority !== priorityFilter) return false;
      if (overdueOnly) {
        if (t.status === 'Completed' || t.status === 'Cancelled' || t.dueDate >= today) {
          return false;
        }
      }
      if (search.trim()) {
        const q = search.toLowerCase();
        return (
          t.id.toLowerCase().includes(q) ||
          t.title.toLowerCase().includes(q) ||
          t.projectReference.toLowerCase().includes(q) ||
          getEmpName(t.assignedToId).toLowerCase().includes(q)
        );
      }
      return true;
    });
  }, [tasks, scope, currentUser, deptFilter, assigneeFilter, statusFilter, priorityFilter, overdueOnly, search, today]);

  const assignableEmployees = useMemo(() => {
    if (currentUser.roleId === 'hod') {
      return employees.filter(
        (e) => e.status === 'Active' && e.departmentId === currentUser.departmentId,
      );
    }
    return employees.filter((e) => e.status === 'Active');
  }, [employees, currentUser]);

  async function handleCreateTask(e: React.FormEvent) {
    e.preventDefault();
    setCreateError(null);
    try {
      const checklistLabels = form.checklistRaw
        .split('\n')
        .map((label) => label.trim())
        .filter(Boolean);
      const res = await apiFetch<{ task: TaskItem }>('/api/tasks', {
        method: 'POST',
        body: JSON.stringify({
          title: form.title,
          description: form.description,
          departmentId: form.departmentId,
          assignedToId: form.assignedToId,
          priority: form.priority,
          startDate: form.startDate,
          dueDate: form.dueDate,
          visibility: form.visibility,
          projectReference: form.projectReference,
          remarks: form.remarks,
          checklistLabels,
        }),
      });
      onSetCreateModalOpen(false);
      setForm({
        ...form,
        title: '',
        description: '',
        remarks: '',
        checklistRaw: '',
      });
      await onRefresh();
      onSelectTask(res.task);
    } catch (err) {
      setCreateError(err instanceof Error ? err.message : 'Unable to create task');
    }
  }

  async function updateTask(taskId: string, payload: Record<string, unknown>) {
    setDetailError(null);
    try {
      const res = await apiFetch<{ task: TaskItem }>(`/api/tasks/${taskId}`, {
        method: 'PATCH',
        body: JSON.stringify(payload),
      });
      onSelectTask(res.task);
      await onRefresh();
    } catch (err) {
      setDetailError(err instanceof Error ? err.message : 'Failed to update task');
    }
  }

  async function handleAddComment(e: React.FormEvent) {
    e.preventDefault();
    if (!selectedTask || !commentText.trim()) return;
    await updateTask(selectedTask.id, { newComment: commentText });
    setCommentText('');
  }

  async function handleAddAttachment(e: React.FormEvent) {
    e.preventDefault();
    if (!selectedTask || !attachmentName.trim()) return;
    await updateTask(selectedTask.id, { newAttachmentName: attachmentName });
    setAttachmentName('');
  }

  const scopeTitle =
    scope === 'md-private'
      ? 'MD Private Directives'
      : scope === 'my'
        ? 'My Assigned Tasks'
        : scope === 'team'
          ? 'Department Team Tasks'
          : 'Organization Task Management';

  return (
    <div className="space-y-6">
      {/* Header & Scope Tabs */}
      <div className="flex flex-col md:flex-row md:items-center md:justify-between gap-4">
        <div>
          <h1 className="font-display text-2xl font-bold text-slate-900">{scopeTitle}</h1>
          <p className="text-sm text-slate-600 mt-0.5">
            {filteredTasks.length} tasks shown ·{' '}
            {currentUser.roleId === 'md'
              ? 'MD-private tasks remain isolated from all other accounts'
              : 'Visibility enforced by backend RBAC policies'}
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-3">
          <div className="flex items-center gap-1 p-1 bg-slate-100 rounded-lg border border-slate-200">
            {(currentUser.roleId === 'md' || currentUser.roleId === 'gm') && (
              <button
                type="button"
                onClick={() => onChangeScope('all')}
                className={`px-3 py-1.5 text-xs font-medium rounded-md whitespace-nowrap ${
                  scope === 'all' ? 'bg-white text-slate-900 shadow-sm' : 'text-slate-600 hover:text-slate-900'
                }`}
              >
                All Tasks
              </button>
            )}
            <button
              type="button"
              onClick={() => onChangeScope('my')}
              className={`px-3 py-1.5 text-xs font-medium rounded-md whitespace-nowrap ${
                scope === 'my' ? 'bg-white text-slate-900 shadow-sm' : 'text-slate-600 hover:text-slate-900'
              }`}
            >
              My Tasks
            </button>
            {currentUser.roleId === 'hod' && (
              <button
                type="button"
                onClick={() => onChangeScope('team')}
                className={`px-3 py-1.5 text-xs font-medium rounded-md whitespace-nowrap ${
                  scope === 'team' ? 'bg-white text-slate-900 shadow-sm' : 'text-slate-600 hover:text-slate-900'
                }`}
              >
                Team Tasks
              </button>
            )}
            {currentUser.roleId === 'md' && (
              <button
                type="button"
                onClick={() => onChangeScope('md-private')}
                className={`px-3 py-1.5 text-xs font-medium rounded-md inline-flex items-center gap-1 whitespace-nowrap ${
                  scope === 'md-private'
                    ? 'bg-white text-slate-900 shadow-sm'
                    : 'text-slate-600 hover:text-slate-900'
                }`}
              >
                <Lock className="w-3 h-3" />
                <span>MD Private</span>
              </button>
            )}
          </div>

          {canCreate && (
            <button
              type="button"
              onClick={() => onSetCreateModalOpen(true)}
              className="px-4 py-2 rounded-md bg-blue-700 hover:bg-blue-800 text-white text-xs font-semibold inline-flex items-center gap-1.5 whitespace-nowrap shrink-0"
            >
              <Plus className="w-4 h-4" />
              <span>Create Task</span>
            </button>
          )}
        </div>
      </div>

      {/* Filter Toolbar */}
      <section className="vesta-surface p-4 flex flex-wrap items-center gap-3">
        <div className="relative flex-1 min-w-[220px]">
          <Search className="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search Task ID, title, project, assignee..."
            className="w-full pl-9 pr-3 py-1.5 text-sm rounded-md border border-slate-300 bg-white focus:outline-none focus:ring-2 focus:ring-blue-600"
          />
        </div>
        <select
          value={deptFilter}
          onChange={(e) => setDeptFilter(e.target.value)}
          aria-label="Filter by department"
          className="px-3 py-1.5 text-sm rounded-md border border-slate-300 bg-white"
        >
          <option value="all">All Departments</option>
          {departments.map((d) => (
            <option key={d.id} value={d.id}>
              {d.name}
            </option>
          ))}
        </select>
        {scope !== 'my' && (
          <select
            value={assigneeFilter}
            onChange={(e) => setAssigneeFilter(e.target.value)}
            aria-label="Filter by assigned employee"
            className="px-3 py-1.5 text-sm rounded-md border border-slate-300 bg-white"
          >
            <option value="all">All Assignees</option>
            {employees
              .filter((e) => deptFilter === 'all' || e.departmentId === deptFilter)
              .map((e) => (
                <option key={e.id} value={e.id}>
                  {e.fullName}
                </option>
              ))}
          </select>
        )}
        <select
          value={statusFilter}
          onChange={(e) => setStatusFilter(e.target.value)}
          aria-label="Filter by status"
          className="px-3 py-1.5 text-sm rounded-md border border-slate-300 bg-white"
        >
          <option value="all">All Statuses</option>
          {ALL_STATUSES.map((s) => (
            <option key={s} value={s}>
              {s}
            </option>
          ))}
        </select>
        <select
          value={priorityFilter}
          onChange={(e) => setPriorityFilter(e.target.value)}
          aria-label="Filter by priority"
          className="px-3 py-1.5 text-sm rounded-md border border-slate-300 bg-white"
        >
          <option value="all">All Priorities</option>
          <option value="Critical">Critical</option>
          <option value="High">High</option>
          <option value="Medium">Medium</option>
          <option value="Low">Low</option>
        </select>
        <label className="inline-flex items-center gap-2 text-sm text-slate-700 cursor-pointer px-2">
          <input
            type="checkbox"
            checked={overdueOnly}
            onChange={(e) => setOverdueOnly(e.target.checked)}
            className="w-4 h-4 rounded border-slate-300 text-red-600"
          />
          <span>Overdue only</span>
        </label>
      </section>

      {/* Structured Task Table */}
      <section className="vesta-surface overflow-hidden">
        <div className="overflow-x-auto">
          <table className="vesta-table">
            <thead>
              <tr>
                <th>Task ID</th>
                <th>Task Title</th>
                <th>Assigned By</th>
                <th>Assigned To</th>
                <th>Department</th>
                <th>Priority</th>
                <th>Start Date</th>
                <th>Due Date</th>
                <th>Status</th>
                <th>Visibility</th>
                <th className="text-right">Actions</th>
              </tr>
            </thead>
            <tbody>
              {filteredTasks.length === 0 ? (
                <tr>
                  <td colSpan={11} className="text-center py-10 text-slate-500">
                    No tasks match your current filters.
                  </td>
                </tr>
              ) : (
                filteredTasks.map((t) => {
                  const isOverdue =
                    t.status !== 'Completed' && t.status !== 'Cancelled' && t.dueDate < today;
                  const doneCount = t.checklist.filter((c) => c.completed).length;
                  return (
                    <tr key={t.id}>
                      <td className="font-mono text-xs font-semibold text-slate-700 whitespace-nowrap">
                        {t.id}
                      </td>
                      <td className="max-w-xs">
                        <button
                          type="button"
                          onClick={() => onSelectTask(t)}
                          className="font-semibold text-slate-900 hover:text-blue-700 text-left line-clamp-1"
                        >
                          {t.title}
                        </button>
                        <div className="text-xs text-slate-500 mt-0.5">
                          {t.projectReference}
                          {t.checklist.length > 0 && ` · Checklist ${doneCount}/${t.checklist.length}`}
                        </div>
                      </td>
                      <td className="text-slate-700 whitespace-nowrap">{getEmpName(t.assignedById)}</td>
                      <td className="text-slate-800 font-medium whitespace-nowrap">
                        {getEmpName(t.assignedToId)}
                      </td>
                      <td className="text-slate-700 whitespace-nowrap">{getDeptName(t.departmentId)}</td>
                      <td className="whitespace-nowrap">
                        <span
                          className={`text-xs font-semibold ${
                            t.priority === 'Critical'
                              ? 'text-red-700'
                              : t.priority === 'High'
                                ? 'text-amber-700'
                                : 'text-slate-700'
                          }`}
                        >
                          {t.priority}
                        </span>
                      </td>
                      <td className="font-mono text-xs text-slate-600 whitespace-nowrap">{t.startDate}</td>
                      <td className="font-mono text-xs whitespace-nowrap">
                        <span className={isOverdue ? 'text-red-700 font-semibold' : 'text-slate-700'}>
                          {t.dueDate}
                        </span>
                      </td>
                      <td className="whitespace-nowrap">
                        <span
                          className={`text-xs font-semibold inline-flex items-center gap-1 ${
                            isOverdue
                              ? 'text-red-700'
                              : t.status === 'Completed'
                                ? 'text-emerald-700'
                                : t.status === 'Pending Review'
                                  ? 'text-amber-700'
                                  : 'text-blue-700'
                          }`}
                        >
                          {isOverdue && <AlertTriangle className="w-3.5 h-3.5" />}
                          <span>{isOverdue ? `${t.status} (Overdue)` : t.status}</span>
                        </span>
                      </td>
                      <td className="text-xs text-slate-600 whitespace-nowrap">
                        {t.visibility === 'MD-private' ? (
                          <span className="inline-flex items-center gap-1 font-semibold text-slate-900">
                            <Lock className="w-3 h-3" /> MD-private
                          </span>
                        ) : (
                          t.visibility
                        )}
                      </td>
                      <td className="text-right whitespace-nowrap">
                        <button
                          type="button"
                          onClick={() => onSelectTask(t)}
                          className="text-xs font-semibold text-blue-700 hover:text-blue-800"
                        >
                          Open
                        </button>
                      </td>
                    </tr>
                  );
                })
              )}
            </tbody>
          </table>
        </div>
      </section>

      {/* TASK DETAILS DRAWER */}
      {selectedTask && (
        <div className="fixed inset-0 z-50 bg-slate-950/40 flex justify-end">
          <div className="w-full max-w-2xl bg-white h-full overflow-y-auto border-l border-slate-200 p-6 space-y-6">
            <div className="flex items-start justify-between gap-4 pb-4 border-b border-slate-200">
              <div>
                <div className="flex items-center gap-2 text-xs text-slate-500">
                  <span className="font-mono font-semibold text-slate-800">{selectedTask.id}</span>
                  <span aria-hidden="true">·</span>
                  <span>{getDeptName(selectedTask.departmentId)}</span>
                  <span aria-hidden="true">·</span>
                  <span>{selectedTask.visibility}</span>
                </div>
                <h2 className="font-display text-xl font-bold text-slate-900 mt-1">
                  {selectedTask.title}
                </h2>
              </div>
              <button
                type="button"
                onClick={() => onSelectTask(null)}
                aria-label="Close task details"
                className="p-1.5 rounded-md hover:bg-slate-100 text-slate-500"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            {detailError && (
              <p className="text-xs text-red-700 bg-red-50 border border-red-200 p-2.5 rounded">
                {detailError}
              </p>
            )}

            <p className="text-sm text-slate-700 leading-relaxed">{selectedTask.description}</p>

            {/* Metadata Grid */}
            <dl className="grid grid-cols-2 sm:grid-cols-3 gap-4 p-4 rounded-lg bg-slate-50 border border-slate-200 text-xs">
              <div>
                <dt className="text-slate-500">Assigned By</dt>
                <dd className="font-semibold text-slate-900 mt-0.5">
                  {getEmpName(selectedTask.assignedById)}
                </dd>
              </div>
              <div>
                <dt className="text-slate-500">Assigned To</dt>
                <dd className="font-semibold text-slate-900 mt-0.5">
                  {getEmpName(selectedTask.assignedToId)}
                </dd>
              </div>
              <div>
                <dt className="text-slate-500">Priority</dt>
                <dd className="font-semibold text-slate-900 mt-0.5">{selectedTask.priority}</dd>
              </div>
              <div>
                <dt className="text-slate-500">Start Date</dt>
                <dd className="font-mono text-slate-900 mt-0.5">{selectedTask.startDate}</dd>
              </div>
              <div>
                <dt className="text-slate-500">Due Date</dt>
                <dd className="font-mono text-slate-900 mt-0.5">{selectedTask.dueDate}</dd>
              </div>
              <div>
                <dt className="text-slate-500">Project Reference</dt>
                <dd className="font-medium text-slate-900 mt-0.5">{selectedTask.projectReference}</dd>
              </div>
            </dl>

            {/* Status Update Workflow Controls */}
            <div className="space-y-2">
              <label className="block text-xs font-semibold text-slate-700">
                Workflow Status ({selectedTask.status})
              </label>
              <div className="flex flex-wrap gap-2">
                {ALL_STATUSES.map((st) => (
                  <button
                    key={st}
                    type="button"
                    onClick={() => updateTask(selectedTask.id, { status: st })}
                    className={`px-3 py-1.5 text-xs font-medium rounded-md border transition-colors ${
                      selectedTask.status === st
                        ? 'bg-slate-900 text-white border-slate-900'
                        : 'bg-white text-slate-700 border-slate-300 hover:bg-slate-50'
                    }`}
                  >
                    {st}
                  </button>
                ))}
              </div>
            </div>

            {/* Interactive Task Checklist */}
            <section className="space-y-3 pt-4 border-t border-slate-200">
              {(() => {
                const total = selectedTask.checklist.length;
                const done = selectedTask.checklist.filter((c) => c.completed).length;
                const pct = total > 0 ? Math.round((done / total) * 100) : 0;
                return (
                  <>
                    <div className="flex items-center justify-between">
                      <h3 className="font-display text-sm font-semibold text-slate-900">
                        Task Checklist ({done}/{total})
                      </h3>
                      <span className="font-mono text-xs font-semibold text-blue-700 tabular-nums">
                        {pct}% complete
                      </span>
                    </div>
                    <div className="w-full h-1.5 bg-slate-100 rounded-full overflow-hidden">
                      <div
                        className="h-full bg-blue-700 transition-all"
                        style={{ width: `${pct}%` }}
                      />
                    </div>
                    <div className="space-y-1.5">
                      {selectedTask.checklist.length === 0 ? (
                        <p className="text-xs text-slate-500">No checklist items configured.</p>
                      ) : (
                        selectedTask.checklist.map((item) => (
                          <button
                            key={item.id}
                            type="button"
                            onClick={() =>
                              updateTask(selectedTask.id, { toggleChecklistItemId: item.id })
                            }
                            className="w-full text-left px-3 py-2 rounded border border-slate-200 hover:bg-slate-50 flex items-center justify-between gap-3 text-sm"
                          >
                            <span className="flex items-center gap-2.5">
                              {item.completed ? (
                                <CheckSquare className="w-4 h-4 text-emerald-600 shrink-0" />
                              ) : (
                                <Square className="w-4 h-4 text-slate-400 shrink-0" />
                              )}
                              <span
                                className={
                                  item.completed ? 'line-through text-slate-500' : 'text-slate-900'
                                }
                              >
                                {item.label}
                              </span>
                            </span>
                            {item.completedAt && (
                              <span className="font-mono text-xs text-slate-400 shrink-0">
                                {formatISTDateTime(item.completedAt)}
                              </span>
                            )}
                          </button>
                        ))
                      )}
                    </div>
                  </>
                );
              })()}
            </section>

            {/* Attachments & Comments */}
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-6 pt-4 border-t border-slate-200">
              <section className="space-y-3">
                <h3 className="font-display text-sm font-semibold text-slate-900 flex items-center gap-1.5">
                  <Paperclip className="w-4 h-4 text-slate-500" />
                  <span>Supporting Attachments ({selectedTask.attachments.length})</span>
                </h3>
                <div className="space-y-1.5">
                  {selectedTask.attachments.map((att) => (
                    <div
                      key={att.id}
                      className="px-3 py-2 rounded border border-slate-200 text-xs flex items-center justify-between"
                    >
                      <span className="font-medium text-slate-800 truncate">{att.name}</span>
                      <span className="font-mono text-slate-500 shrink-0 ml-2">{att.size}</span>
                    </div>
                  ))}
                </div>
                <form onSubmit={handleAddAttachment} className="flex gap-2">
                  <input
                    type="text"
                    value={attachmentName}
                    onChange={(e) => setAttachmentName(e.target.value)}
                    placeholder="Document filename.pdf"
                    className="flex-1 px-2.5 py-1.5 text-xs rounded border border-slate-300"
                  />
                  <button
                    type="submit"
                    className="px-3 py-1.5 text-xs font-semibold rounded border border-slate-300 bg-white hover:bg-slate-50"
                  >
                    Attach
                  </button>
                </form>
              </section>

              <section className="space-y-3">
                <h3 className="font-display text-sm font-semibold text-slate-900 flex items-center gap-1.5">
                  <MessageSquare className="w-4 h-4 text-slate-500" />
                  <span>Comments ({selectedTask.comments.length})</span>
                </h3>
                <div className="space-y-2 max-h-40 overflow-y-auto">
                  {selectedTask.comments.map((c) => (
                    <div key={c.id} className="p-2.5 rounded bg-slate-50 border border-slate-200 text-xs">
                      <div className="font-semibold text-slate-900">{getEmpName(c.authorId)}</div>
                      <p className="text-slate-700 mt-0.5">{c.text}</p>
                    </div>
                  ))}
                </div>
                <form onSubmit={handleAddComment} className="flex gap-2">
                  <input
                    type="text"
                    value={commentText}
                    onChange={(e) => setCommentText(e.target.value)}
                    placeholder="Add progress remark..."
                    className="flex-1 px-2.5 py-1.5 text-xs rounded border border-slate-300"
                  />
                  <button
                    type="submit"
                    className="px-3 py-1.5 text-xs font-semibold rounded bg-blue-700 text-white hover:bg-blue-800"
                  >
                    Post
                  </button>
                </form>
              </section>
            </div>

            {/* Activity History */}
            <section className="pt-4 border-t border-slate-200 space-y-2">
              <h3 className="font-display text-sm font-semibold text-slate-900">
                Task Activity History
              </h3>
              <div className="divide-y divide-slate-200 border border-slate-200 rounded-md">
                {selectedTask.activityLogs.map((log) => (
                  <div key={log.id} className="px-3.5 py-2.5 text-xs flex items-start justify-between gap-3">
                    <div>
                      <span className="font-semibold text-slate-900">{log.action}</span>
                      <span className="text-slate-600"> — {log.detail}</span>
                      <div className="text-slate-500 mt-0.5">By {getEmpName(log.userId)}</div>
                    </div>
                    <span className="font-mono text-slate-500 shrink-0">
                      {formatISTDateTime(log.timestamp)}
                    </span>
                  </div>
                ))}
              </div>
            </section>
          </div>
        </div>
      )}

      {/* CREATE TASK MODAL */}
      {createModalOpen && (
        <div className="fixed inset-0 z-50 bg-slate-950/40 flex items-center justify-center p-4">
          <form
            onSubmit={handleCreateTask}
            className="w-full max-w-2xl bg-white rounded-lg border border-slate-200 p-6 space-y-4 max-h-[90vh] overflow-y-auto"
          >
            <div className="flex items-center justify-between">
              <h3 className="font-display text-lg font-bold text-slate-900">
                Create &amp; Assign Task
              </h3>
              <button type="button" onClick={() => onSetCreateModalOpen(false)}>
                <X className="w-5 h-5 text-slate-500" />
              </button>
            </div>
            {createError && (
              <p className="text-xs text-red-700 bg-red-50 border border-red-200 p-2.5 rounded">
                {createError}
              </p>
            )}
            <div>
              <label className="block text-xs font-medium text-slate-700 mb-1">Task Title</label>
              <input
                required
                value={form.title}
                onChange={(e) => setForm({ ...form, title: e.target.value })}
                placeholder="e.g. Finalize Tower C Structural Reinforcement Audit"
                className="w-full px-3 py-2 text-sm rounded border border-slate-300"
              />
            </div>
            <div>
              <label className="block text-xs font-medium text-slate-700 mb-1">
                Task Description
              </label>
              <textarea
                rows={3}
                value={form.description}
                onChange={(e) => setForm({ ...form, description: e.target.value })}
                className="w-full px-3 py-2 text-sm rounded border border-slate-300"
              />
            </div>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">Department</label>
                <select
                  value={form.departmentId}
                  disabled={currentUser.roleId === 'hod'}
                  onChange={(e) => setForm({ ...form, departmentId: e.target.value })}
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300 bg-white disabled:bg-slate-100"
                >
                  {departments.map((d) => (
                    <option key={d.id} value={d.id}>
                      {d.name}
                    </option>
                  ))}
                </select>
              </div>
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">Assign To</label>
                <select
                  value={form.assignedToId}
                  onChange={(e) => setForm({ ...form, assignedToId: e.target.value })}
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300 bg-white"
                >
                  {assignableEmployees.map((emp) => (
                    <option key={emp.id} value={emp.id}>
                      {emp.fullName} ({emp.designation})
                    </option>
                  ))}
                </select>
              </div>
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">Priority</label>
                <select
                  value={form.priority}
                  onChange={(e) => setForm({ ...form, priority: e.target.value as TaskPriority })}
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300 bg-white"
                >
                  <option value="Low">Low</option>
                  <option value="Medium">Medium</option>
                  <option value="High">High</option>
                  <option value="Critical">Critical</option>
                </select>
              </div>
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">Visibility</label>
                <select
                  value={form.visibility}
                  onChange={(e) => setForm({ ...form, visibility: e.target.value as TaskVisibility })}
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300 bg-white"
                >
                  <option value="Organization-wide">Organization-wide</option>
                  <option value="Department-only">Department-only</option>
                  <option value="Assigned users only">Assigned users only</option>
                  {currentUser.roleId === 'md' && (
                    <option value="MD-private">MD-private (Strict Privacy)</option>
                  )}
                </select>
              </div>
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">Start Date</label>
                <input
                  type="date"
                  required
                  value={form.startDate}
                  onChange={(e) => setForm({ ...form, startDate: e.target.value })}
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300"
                />
              </div>
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">Due Date</label>
                <input
                  type="date"
                  required
                  value={form.dueDate}
                  onChange={(e) => setForm({ ...form, dueDate: e.target.value })}
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300"
                />
              </div>
            </div>
            <div>
              <label className="block text-xs font-medium text-slate-700 mb-1">
                Project Reference
              </label>
              <input
                value={form.projectReference}
                onChange={(e) => setForm({ ...form, projectReference: e.target.value })}
                className="w-full px-3 py-2 text-sm rounded border border-slate-300"
              />
            </div>
            <div>
              <label className="block text-xs font-medium text-slate-700 mb-1">
                Task Checklist Items (one per line)
              </label>
              <textarea
                rows={3}
                value={form.checklistRaw}
                onChange={(e) => setForm({ ...form, checklistRaw: e.target.value })}
                className="w-full px-3 py-2 text-sm rounded border border-slate-300 font-mono"
              />
            </div>
            <div className="flex justify-end gap-2 pt-2">
              <button
                type="button"
                onClick={() => onSetCreateModalOpen(false)}
                className="px-4 py-2 text-xs font-medium rounded border border-slate-300 text-slate-700"
              >
                Cancel
              </button>
              <button
                type="submit"
                className="px-4 py-2 text-xs font-semibold rounded bg-blue-700 hover:bg-blue-800 text-white"
              >
                Create &amp; Notify Assignee
              </button>
            </div>
          </form>
        </div>
      )}
    </div>
  );
};
