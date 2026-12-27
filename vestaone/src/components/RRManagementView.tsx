import React, { useMemo, useState } from 'react';
import {
  CheckCircle2,
  CheckSquare,
  Plus,
  RefreshCw,
  Square,
  X,
} from 'lucide-react';
import { apiFetch, formatISTDateTime, getTodayISTClient } from '../lib/api';
import type {
  ChecklistInstance,
  Department,
  Employee,
  RRFrequency,
  RRTemplate,
  Responsibility,
} from '../types/vesta';

interface RRManagementViewProps {
  subView: 'my-checklist' | 'my-responsibilities' | 'monitoring' | 'responsibilities' | 'templates';
  currentUser: Employee;
  departments: Department[];
  employees: Employee[];
  templates: RRTemplate[];
  responsibilities: Responsibility[];
  checklists: ChecklistInstance[];
  onRefresh: () => Promise<void>;
  onChangeSubView: (v: 'my-checklist' | 'my-responsibilities' | 'monitoring' | 'responsibilities' | 'templates') => void;
}

export const RRManagementView: React.FC<RRManagementViewProps> = ({
  subView,
  currentUser,
  departments,
  employees,
  templates,
  responsibilities,
  checklists,
  onRefresh,
  onChangeSubView,
}) => {
  const canManage = currentUser.roleId !== 'employee';
  const [deptFilter, setDeptFilter] = useState('all');
  const [freqFilter, setFreqFilter] = useState('all');
  const [statusFilter, setStatusFilter] = useState('all');
  const [genMessage, setGenMessage] = useState<string | null>(null);
  const [remarksDraft, setRemarksDraft] = useState<Record<string, string>>({});

  // Assign R&R modal
  const [assignModalOpen, setAssignModalOpen] = useState(false);
  const [assignForm, setAssignForm] = useState({
    templateId: '',
    title: '',
    description: '',
    departmentId: currentUser.departmentId || departments[0]?.id || 'dept-proj',
    assignedEmployeeId: currentUser.id,
    frequency: 'Daily' as RRFrequency,
    effectiveStartDate: getTodayISTClient(),
    itemsRaw: 'Review daily operational log\nVerify compliance record\nSubmit summary update',
  });

  // Template modal
  const [tplModalOpen, setTplModalOpen] = useState(false);
  const [tplForm, setTplForm] = useState({
    title: '',
    description: '',
    departmentId: currentUser.departmentId || departments[0]?.id || 'dept-proj',
    frequency: 'Daily' as RRFrequency,
    itemsRaw: 'Inspect deliverable\nConfirm checklist entry',
  });

  const getEmpName = (id: string) => employees.find((e) => e.id === id)?.fullName || id;
  const getDeptName = (id: string) => departments.find((d) => d.id === id)?.name || 'General';

  const myChecklists = useMemo(
    () => checklists.filter((c) => c.assignedEmployeeId === currentUser.id),
    [checklists, currentUser.id],
  );

  const filteredMonitoring = useMemo(() => {
    return checklists.filter((c) => {
      if (deptFilter !== 'all' && c.departmentId !== deptFilter) return false;
      if (freqFilter !== 'all' && c.frequency !== freqFilter) return false;
      if (statusFilter !== 'all' && c.status !== statusFilter) return false;
      return true;
    });
  }, [checklists, deptFilter, freqFilter, statusFilter]);

  async function toggleChecklistItem(checklistId: string, itemId: string) {
    const key = `${checklistId}:${itemId}`;
    await apiFetch(`/api/rr/checklists/${checklistId}`, {
      method: 'PATCH',
      body: JSON.stringify({
        itemId,
        remarks: remarksDraft[key],
      }),
    });
    await onRefresh();
  }

  async function reviewChecklist(checklistId: string, reviewAction: 'approve' | 'reopen') {
    await apiFetch(`/api/rr/checklists/${checklistId}`, {
      method: 'PATCH',
      body: JSON.stringify({ reviewAction }),
    });
    await onRefresh();
  }

  async function handleGenerateChecklists() {
    setGenMessage(null);
    const res = await apiFetch<{ createdCount: number }>('/api/rr/checklists/generate', {
      method: 'POST',
      body: JSON.stringify({ date: getTodayISTClient() }),
    });
    setGenMessage(
      res.createdCount > 0
        ? `Generated ${res.createdCount} new checklist instance(s) for today.`
        : 'All active R&R responsibilities already have checklist instances for this period (duplicate generation prevented).',
    );
    await onRefresh();
  }

  async function handleAssignSubmit(e: React.FormEvent) {
    e.preventDefault();
    const itemLabels = assignForm.itemsRaw
      .split('\n')
      .map((s) => s.trim())
      .filter(Boolean);
    await apiFetch('/api/rr/responsibilities', {
      method: 'POST',
      body: JSON.stringify({
        templateId: assignForm.templateId || null,
        title: assignForm.title,
        description: assignForm.description,
        departmentId: assignForm.departmentId,
        assignedEmployeeId: assignForm.assignedEmployeeId,
        frequency: assignForm.frequency,
        effectiveStartDate: assignForm.effectiveStartDate,
        itemLabels,
      }),
    });
    setAssignModalOpen(false);
    await onRefresh();
  }

  async function handleTemplateSubmit(e: React.FormEvent) {
    e.preventDefault();
    const checklistItems = tplForm.itemsRaw
      .split('\n')
      .map((s) => s.trim())
      .filter(Boolean);
    await apiFetch('/api/rr/templates', {
      method: 'POST',
      body: JSON.stringify({
        title: tplForm.title,
        description: tplForm.description,
        departmentId: tplForm.departmentId,
        frequency: tplForm.frequency,
        checklistItems,
      }),
    });
    setTplModalOpen(false);
    await onRefresh();
  }

  function applyTemplateToAssign(tplId: string) {
    const tpl = templates.find((t) => t.id === tplId);
    if (!tpl) {
      setAssignForm({ ...assignForm, templateId: '' });
      return;
    }
    setAssignForm({
      ...assignForm,
      templateId: tpl.id,
      title: tpl.title,
      description: tpl.description,
      departmentId: tpl.departmentId,
      frequency: tpl.frequency,
      itemsRaw: tpl.checklistItems.join('\n'),
    });
  }

  return (
    <div className="space-y-6">
      {/* Header & Tabs */}
      <div className="flex flex-col md:flex-row md:items-center md:justify-between gap-4">
        <div>
          <h1 className="font-display text-2xl font-bold text-slate-900">
            Roles &amp; Responsibilities (R&amp;R)
          </h1>
          <p className="text-sm text-slate-600 mt-0.5">
            Ongoing role responsibilities and automated daily, weekly, and monthly checklist cycles
          </p>
        </div>
        <div className="flex flex-wrap items-center gap-2">
          <div className="flex items-center gap-1 p-1 bg-slate-100 rounded-lg border border-slate-200">
            <button
              type="button"
              onClick={() => onChangeSubView('my-checklist')}
              className={`px-3 py-1.5 text-xs font-medium rounded-md whitespace-nowrap ${
                subView === 'my-checklist'
                  ? 'bg-white text-slate-900 shadow-sm'
                  : 'text-slate-600 hover:text-slate-900'
              }`}
            >
              My Checklist
            </button>
            <button
              type="button"
              onClick={() => onChangeSubView('my-responsibilities')}
              className={`px-3 py-1.5 text-xs font-medium rounded-md whitespace-nowrap ${
                subView === 'my-responsibilities'
                  ? 'bg-white text-slate-900 shadow-sm'
                  : 'text-slate-600 hover:text-slate-900'
              }`}
            >
              My Responsibilities
            </button>
            {canManage && (
              <>
                <button
                  type="button"
                  onClick={() => onChangeSubView('monitoring')}
                  className={`px-3 py-1.5 text-xs font-medium rounded-md whitespace-nowrap ${
                    subView === 'monitoring'
                      ? 'bg-white text-slate-900 shadow-sm'
                      : 'text-slate-600 hover:text-slate-900'
                  }`}
                >
                  R&amp;R Monitoring
                </button>
                <button
                  type="button"
                  onClick={() => onChangeSubView('responsibilities')}
                  className={`px-3 py-1.5 text-xs font-medium rounded-md whitespace-nowrap ${
                    subView === 'responsibilities'
                      ? 'bg-white text-slate-900 shadow-sm'
                      : 'text-slate-600 hover:text-slate-900'
                  }`}
                >
                  Assignments
                </button>
                <button
                  type="button"
                  onClick={() => onChangeSubView('templates')}
                  className={`px-3 py-1.5 text-xs font-medium rounded-md whitespace-nowrap ${
                    subView === 'templates'
                      ? 'bg-white text-slate-900 shadow-sm'
                      : 'text-slate-600 hover:text-slate-900'
                  }`}
                >
                  Templates
                </button>
              </>
            )}
          </div>
          {canManage && (
            <button
              type="button"
              onClick={handleGenerateChecklists}
              className="px-3.5 py-2 rounded-md border border-slate-300 bg-white hover:bg-slate-50 text-slate-800 text-xs font-semibold inline-flex items-center gap-1.5 whitespace-nowrap shrink-0"
            >
              <RefreshCw className="w-3.5 h-3.5" />
              <span>Run Checklist Generator</span>
            </button>
          )}
        </div>
      </div>

      {genMessage && (
        <div className="p-3.5 rounded-lg border border-blue-200 bg-blue-50 text-blue-900 text-sm flex items-center justify-between">
          <span>{genMessage}</span>
          <button type="button" onClick={() => setGenMessage(null)}>
            <X className="w-4 h-4" />
          </button>
        </div>
      )}

      {/* MY CHECKLIST VIEW */}
      {subView === 'my-checklist' && (
        <div className="space-y-4">
          {myChecklists.length === 0 ? (
            <div className="vesta-surface p-10 text-center text-sm text-slate-500">
              No recurring checklists are currently assigned to your account.
            </div>
          ) : (
            myChecklists.map((inst) => {
              const done = inst.items.filter((i) => i.completed).length;
              const pct = inst.items.length ? Math.round((done / inst.items.length) * 100) : 0;
              return (
                <article key={inst.id} className="vesta-surface overflow-hidden">
                  <div className="px-5 py-4 border-b border-slate-200 flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
                    <div>
                      <div className="flex items-center gap-2 text-xs text-slate-500">
                        <span className="font-mono font-semibold text-slate-700">{inst.id}</span>
                        <span aria-hidden="true">·</span>
                        <span>{inst.frequency} Cycle</span>
                        <span aria-hidden="true">·</span>
                        <span className="font-mono">Period: {inst.periodKey}</span>
                        <span aria-hidden="true">·</span>
                        <span>Due {inst.dueDate}</span>
                      </div>
                      <h2 className="font-display text-base font-bold text-slate-900 mt-1">
                        {inst.title}
                      </h2>
                    </div>
                    <div className="flex items-center gap-4 shrink-0">
                      <span className="font-mono text-xs font-semibold text-slate-700 tabular-nums">
                        {done}/{inst.items.length} ({pct}%)
                      </span>
                      <span
                        className={`text-xs font-semibold ${
                          inst.status === 'Completed'
                            ? 'text-emerald-700'
                            : inst.status === 'Missed'
                              ? 'text-red-700'
                              : 'text-blue-700'
                        }`}
                      >
                        {inst.status}
                      </span>
                    </div>
                  </div>
                  <div className="divide-y divide-slate-200">
                    {inst.items.map((item) => {
                      const key = `${inst.id}:${item.id}`;
                      return (
                        <div
                          key={item.id}
                          className="px-5 py-3 flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3"
                        >
                          <button
                            type="button"
                            onClick={() => toggleChecklistItem(inst.id, item.id)}
                            className="flex items-start gap-2.5 text-left text-sm"
                          >
                            {item.completed ? (
                              <CheckSquare className="w-4 h-4 text-emerald-600 mt-0.5 shrink-0" />
                            ) : (
                              <Square className="w-4 h-4 text-slate-400 mt-0.5 shrink-0" />
                            )}
                            <div>
                              <span
                                className={
                                  item.completed
                                    ? 'line-through text-slate-500 font-medium'
                                    : 'text-slate-900 font-medium'
                                }
                              >
                                {item.label}
                              </span>
                              {item.completedAt && (
                                <p className="font-mono text-xs text-slate-400 mt-0.5">
                                  Completed {formatISTDateTime(item.completedAt)}
                                </p>
                              )}
                            </div>
                          </button>
                          <input
                            type="text"
                            value={remarksDraft[key] ?? item.remarks}
                            onChange={(e) =>
                              setRemarksDraft((prev) => ({ ...prev, [key]: e.target.value }))
                            }
                            placeholder="Add verification remark..."
                            className="px-2.5 py-1 text-xs rounded border border-slate-200 bg-slate-50 w-full sm:w-64"
                          />
                        </div>
                      );
                    })}
                  </div>
                </article>
              );
            })
          )}
        </div>
      )}

      {/* MY ASSIGNED RESPONSIBILITIES */}
      {subView === 'my-responsibilities' && (
        <section className="space-y-4">
          <div className="vesta-surface p-5">
            <h2 className="font-display text-base font-semibold text-slate-900">
              My Assigned Responsibilities (Roles &amp; Responsibilities)
            </h2>
            <p className="text-xs text-slate-500 mt-0.5">
              Ongoing recurring job requirements, assigned checklist definitions, and review cadence
            </p>
          </div>
          {responsibilities.filter((r) => r.assignedEmployeeId === currentUser.id).length === 0 ? (
            <div className="vesta-surface p-10 text-center text-sm text-slate-500">
              No recurring responsibilities are currently assigned to your account.
            </div>
          ) : (
            <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
              {responsibilities
                .filter((r) => r.assignedEmployeeId === currentUser.id)
                .map((r) => (
                  <article key={r.id} className="vesta-surface p-5 space-y-4 flex flex-col justify-between">
                    <div>
                      <div className="flex items-center justify-between gap-2">
                        <span className="font-mono text-xs font-semibold text-blue-700 bg-blue-50 px-2 py-0.5 rounded">
                          {r.id}
                        </span>
                        <span className="text-xs font-semibold px-2 py-0.5 rounded bg-emerald-50 text-emerald-700">
                          {r.frequency} Schedule
                        </span>
                      </div>
                      <h3 className="font-display text-base font-bold text-slate-900 mt-2">
                        {r.title}
                      </h3>
                      <p className="text-xs text-slate-600 mt-1 leading-relaxed">
                        {r.description}
                      </p>
                      <div className="mt-4 pt-3 border-t border-slate-100">
                        <p className="text-xs font-semibold text-slate-700 mb-2">
                          Standard Checklist Items ({r.checklistItems.length}):
                        </p>
                        <ul className="space-y-1.5 text-xs text-slate-600">
                          {r.checklistItems.map((item, idx) => (
                            <li key={item.id} className="flex items-start gap-2">
                              <span className="font-mono text-[10px] text-slate-400 mt-0.5">{idx + 1}.</span>
                              <span>{item.label}</span>
                            </li>
                          ))}
                        </ul>
                      </div>
                    </div>
                    <div className="pt-3 border-t border-slate-100 flex items-center justify-between text-xs">
                      <span className="text-slate-500">
                        Reviewer: {getEmpName(r.reviewerId || '')}
                      </span>
                      <button
                        type="button"
                        onClick={() => onChangeSubView('my-checklist')}
                        className="px-3 py-1.5 bg-blue-700 hover:bg-blue-800 text-white font-medium rounded text-xs transition-colors"
                      >
                        Open Active Checklist
                      </button>
                    </div>
                  </article>
                ))}
            </div>
          )}
        </section>
      )}

      {/* R&R MONITORING VIEW */}
      {subView === 'monitoring' && (
        <section className="vesta-surface overflow-hidden">
          <div className="px-5 py-4 border-b border-slate-200 flex flex-wrap items-center gap-3">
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
            <select
              value={freqFilter}
              onChange={(e) => setFreqFilter(e.target.value)}
              aria-label="Filter by frequency"
              className="px-3 py-1.5 text-sm rounded-md border border-slate-300 bg-white"
            >
              <option value="all">All Frequencies</option>
              <option value="Daily">Daily</option>
              <option value="Weekly">Weekly</option>
              <option value="Monthly">Monthly</option>
            </select>
            <select
              value={statusFilter}
              onChange={(e) => setStatusFilter(e.target.value)}
              aria-label="Filter by completion status"
              className="px-3 py-1.5 text-sm rounded-md border border-slate-300 bg-white"
            >
              <option value="all">All Statuses</option>
              <option value="Not Started">Not Started</option>
              <option value="In Progress">In Progress</option>
              <option value="Completed">Completed</option>
              <option value="Missed">Missed</option>
              <option value="Pending Review">Pending Review</option>
            </select>
          </div>
          <div className="overflow-x-auto">
            <table className="vesta-table">
              <thead>
                <tr>
                  <th>Checklist ID</th>
                  <th>Responsibility</th>
                  <th>Department</th>
                  <th>Employee</th>
                  <th>Frequency</th>
                  <th>Period</th>
                  <th className="text-right">Done / Total</th>
                  <th className="text-right">Completion</th>
                  <th>Status</th>
                  <th className="text-right">Review</th>
                </tr>
              </thead>
              <tbody>
                {filteredMonitoring.map((c) => {
                  const done = c.items.filter((i) => i.completed).length;
                  const pct = c.items.length ? Math.round((done / c.items.length) * 100) : 0;
                  return (
                    <tr key={c.id}>
                      <td className="font-mono text-xs font-semibold text-slate-700">{c.id}</td>
                      <td className="font-semibold text-slate-900">{c.title}</td>
                      <td className="text-slate-700">{getDeptName(c.departmentId)}</td>
                      <td className="text-slate-700">{getEmpName(c.assignedEmployeeId)}</td>
                      <td className="text-slate-700">{c.frequency}</td>
                      <td className="font-mono text-xs text-slate-600">{c.periodKey}</td>
                      <td className="text-right font-mono tabular-nums">
                        {done}/{c.items.length}
                      </td>
                      <td className="text-right font-mono tabular-nums font-semibold">{pct}%</td>
                      <td>
                        <span
                          className={`text-xs font-semibold ${
                            c.status === 'Completed'
                              ? 'text-emerald-700'
                              : c.status === 'Missed'
                                ? 'text-red-700'
                                : 'text-blue-700'
                          }`}
                        >
                          {c.status}
                        </span>
                      </td>
                      <td className="text-right whitespace-nowrap">
                        {c.status === 'Pending Review' ? (
                          <button
                            type="button"
                            onClick={() => reviewChecklist(c.id, 'approve')}
                            className="text-xs font-semibold text-emerald-700 hover:text-emerald-800 inline-flex items-center gap-1"
                          >
                            <CheckCircle2 className="w-3.5 h-3.5" />
                            <span>Approve</span>
                          </button>
                        ) : (
                          <span className="text-xs text-slate-400">
                            {c.reviewedById ? `Reviewed by ${getEmpName(c.reviewedById)}` : 'Auto-tracked'}
                          </span>
                        )}
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </section>
      )}

      {/* ASSIGNED RESPONSIBILITIES */}
      {subView === 'responsibilities' && (
        <section className="vesta-surface overflow-hidden">
          <div className="px-5 py-4 border-b border-slate-200 flex items-center justify-between">
            <div>
              <h2 className="font-display text-base font-semibold text-slate-900">
                Active Department Responsibilities
              </h2>
              <p className="text-xs text-slate-500 mt-0.5">
                Recurring role definitions generating scheduled checklists without overwriting past records
              </p>
            </div>
            <button
              type="button"
              onClick={() => setAssignModalOpen(true)}
              className="px-3.5 py-2 rounded-md bg-blue-700 hover:bg-blue-800 text-white text-xs font-semibold inline-flex items-center gap-1.5 whitespace-nowrap"
            >
              <Plus className="w-3.5 h-3.5" />
              <span>Assign Responsibility</span>
            </button>
          </div>
          <div className="overflow-x-auto">
            <table className="vesta-table">
              <thead>
                <tr>
                  <th>R&amp;R ID</th>
                  <th>Title</th>
                  <th>Department</th>
                  <th>Assigned Employee</th>
                  <th>Frequency</th>
                  <th className="text-right">Checklist Items</th>
                  <th>Effective Start</th>
                  <th>Status</th>
                </tr>
              </thead>
              <tbody>
                {responsibilities.map((r) => (
                  <tr key={r.id}>
                    <td className="font-mono text-xs font-semibold text-slate-700">{r.id}</td>
                    <td>
                      <div className="font-semibold text-slate-900">{r.title}</div>
                      <div className="text-xs text-slate-500">{r.description}</div>
                    </td>
                    <td className="text-slate-700">{getDeptName(r.departmentId)}</td>
                    <td className="text-slate-800 font-medium">{getEmpName(r.assignedEmployeeId)}</td>
                    <td className="text-slate-700">{r.frequency}</td>
                    <td className="text-right font-mono tabular-nums">{r.checklistItems.length}</td>
                    <td className="font-mono text-xs text-slate-600">{r.effectiveStartDate}</td>
                    <td>
                      <span className="text-xs font-semibold text-emerald-700">{r.status}</span>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      )}

      {/* R&R TEMPLATES */}
      {subView === 'templates' && (
        <section className="space-y-4">
          <div className="flex items-center justify-between">
            <p className="text-xs text-slate-600">
              Illustrative department-wise R&amp;R templates configurable by Vesta management.
            </p>
            <button
              type="button"
              onClick={() => setTplModalOpen(true)}
              className="px-3.5 py-2 rounded-md bg-blue-700 hover:bg-blue-800 text-white text-xs font-semibold inline-flex items-center gap-1.5 whitespace-nowrap"
            >
              <Plus className="w-3.5 h-3.5" />
              <span>Create Template</span>
            </button>
          </div>
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
            {templates.map((tpl) => (
              <article key={tpl.id} className="vesta-surface p-5 flex flex-col justify-between">
                <div>
                  <div className="flex items-center justify-between text-xs text-slate-500">
                    <span>{getDeptName(tpl.departmentId)}</span>
                    <span className="font-medium text-slate-700">{tpl.frequency}</span>
                  </div>
                  <h3 className="font-display text-base font-bold text-slate-900 mt-1.5">
                    {tpl.title}
                  </h3>
                  <p className="text-xs text-slate-600 mt-1">{tpl.description}</p>
                  <ul className="mt-4 space-y-1.5 text-xs text-slate-700 border-t border-slate-200 pt-3">
                    {tpl.checklistItems.map((it, idx) => (
                      <li key={idx} className="flex items-start gap-2">
                        <span className="font-mono text-slate-400">{idx + 1}.</span>
                        <span>{it}</span>
                      </li>
                    ))}
                  </ul>
                </div>
                <div className="mt-4 pt-3 border-t border-slate-200">
                  <button
                    type="button"
                    onClick={() => {
                      applyTemplateToAssign(tpl.id);
                      setAssignModalOpen(true);
                    }}
                    className="text-xs font-semibold text-blue-700 hover:text-blue-800"
                  >
                    Assign Using Template
                  </button>
                </div>
              </article>
            ))}
          </div>
        </section>
      )}

      {/* ASSIGN R&R MODAL */}
      {assignModalOpen && (
        <div className="fixed inset-0 z-50 bg-slate-950/40 flex items-center justify-center p-4">
          <form
            onSubmit={handleAssignSubmit}
            className="w-full max-w-lg bg-white rounded-lg border border-slate-200 p-6 space-y-4 max-h-[90vh] overflow-y-auto"
          >
            <div className="flex items-center justify-between">
              <h3 className="font-display text-lg font-bold text-slate-900">
                Assign Recurring Responsibility
              </h3>
              <button type="button" onClick={() => setAssignModalOpen(false)}>
                <X className="w-4 h-4 text-slate-500" />
              </button>
            </div>
            <div>
              <label className="block text-xs font-medium text-slate-700 mb-1">
                Start From Template (Optional)
              </label>
              <select
                value={assignForm.templateId}
                onChange={(e) => applyTemplateToAssign(e.target.value)}
                className="w-full px-3 py-2 text-sm rounded border border-slate-300 bg-white"
              >
                <option value="">Custom Responsibility</option>
                {templates.map((t) => (
                  <option key={t.id} value={t.id}>
                    {t.title} ({getDeptName(t.departmentId)})
                  </option>
                ))}
              </select>
            </div>
            <div>
              <label className="block text-xs font-medium text-slate-700 mb-1">
                Responsibility Title
              </label>
              <input
                required
                value={assignForm.title}
                onChange={(e) => setAssignForm({ ...assignForm, title: e.target.value })}
                className="w-full px-3 py-2 text-sm rounded border border-slate-300"
              />
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">Department</label>
                <select
                  value={assignForm.departmentId}
                  onChange={(e) => setAssignForm({ ...assignForm, departmentId: e.target.value })}
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300 bg-white"
                >
                  {departments.map((d) => (
                    <option key={d.id} value={d.id}>
                      {d.name}
                    </option>
                  ))}
                </select>
              </div>
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">
                  Assigned Employee
                </label>
                <select
                  value={assignForm.assignedEmployeeId}
                  onChange={(e) =>
                    setAssignForm({ ...assignForm, assignedEmployeeId: e.target.value })
                  }
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300 bg-white"
                >
                  {employees
                    .filter((e) => e.status === 'Active')
                    .map((emp) => (
                      <option key={emp.id} value={emp.id}>
                        {emp.fullName}
                      </option>
                    ))}
                </select>
              </div>
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">Frequency</label>
                <select
                  value={assignForm.frequency}
                  onChange={(e) =>
                    setAssignForm({ ...assignForm, frequency: e.target.value as RRFrequency })
                  }
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300 bg-white"
                >
                  <option value="Daily">Daily</option>
                  <option value="Weekly">Weekly</option>
                  <option value="Monthly">Monthly</option>
                  <option value="Quarterly">Quarterly</option>
                </select>
              </div>
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">
                  Effective Start Date
                </label>
                <input
                  type="date"
                  value={assignForm.effectiveStartDate}
                  onChange={(e) =>
                    setAssignForm({ ...assignForm, effectiveStartDate: e.target.value })
                  }
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300"
                />
              </div>
            </div>
            <div>
              <label className="block text-xs font-medium text-slate-700 mb-1">
                Checklist Items (one per line)
              </label>
              <textarea
                rows={4}
                required
                value={assignForm.itemsRaw}
                onChange={(e) => setAssignForm({ ...assignForm, itemsRaw: e.target.value })}
                className="w-full px-3 py-2 text-sm rounded border border-slate-300 font-mono"
              />
            </div>
            <div className="flex justify-end gap-2 pt-2">
              <button
                type="button"
                onClick={() => setAssignModalOpen(false)}
                className="px-4 py-2 text-xs font-medium rounded border border-slate-300"
              >
                Cancel
              </button>
              <button
                type="submit"
                className="px-4 py-2 text-xs font-semibold rounded bg-blue-700 text-white hover:bg-blue-800"
              >
                Save &amp; Activate
              </button>
            </div>
          </form>
        </div>
      )}

      {/* CREATE TEMPLATE MODAL */}
      {tplModalOpen && (
        <div className="fixed inset-0 z-50 bg-slate-950/40 flex items-center justify-center p-4">
          <form
            onSubmit={handleTemplateSubmit}
            className="w-full max-w-md bg-white rounded-lg border border-slate-200 p-6 space-y-4"
          >
            <div className="flex items-center justify-between">
              <h3 className="font-display text-lg font-bold text-slate-900">
                Create R&amp;R Template
              </h3>
              <button type="button" onClick={() => setTplModalOpen(false)}>
                <X className="w-4 h-4 text-slate-500" />
              </button>
            </div>
            <div>
              <label className="block text-xs font-medium text-slate-700 mb-1">Title</label>
              <input
                required
                value={tplForm.title}
                onChange={(e) => setTplForm({ ...tplForm, title: e.target.value })}
                className="w-full px-3 py-2 text-sm rounded border border-slate-300"
              />
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">Department</label>
                <select
                  value={tplForm.departmentId}
                  onChange={(e) => setTplForm({ ...tplForm, departmentId: e.target.value })}
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300 bg-white"
                >
                  {departments.map((d) => (
                    <option key={d.id} value={d.id}>
                      {d.name}
                    </option>
                  ))}
                </select>
              </div>
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">Frequency</label>
                <select
                  value={tplForm.frequency}
                  onChange={(e) =>
                    setTplForm({ ...tplForm, frequency: e.target.value as RRFrequency })
                  }
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300 bg-white"
                >
                  <option value="Daily">Daily</option>
                  <option value="Weekly">Weekly</option>
                  <option value="Monthly">Monthly</option>
                  <option value="Quarterly">Quarterly</option>
                </select>
              </div>
            </div>
            <div>
              <label className="block text-xs font-medium text-slate-700 mb-1">
                Checklist Items (one per line)
              </label>
              <textarea
                rows={4}
                required
                value={tplForm.itemsRaw}
                onChange={(e) => setTplForm({ ...tplForm, itemsRaw: e.target.value })}
                className="w-full px-3 py-2 text-sm rounded border border-slate-300 font-mono"
              />
            </div>
            <div className="flex justify-end gap-2 pt-2">
              <button
                type="button"
                onClick={() => setTplModalOpen(false)}
                className="px-4 py-2 text-xs font-medium rounded border border-slate-300"
              >
                Cancel
              </button>
              <button
                type="submit"
                className="px-4 py-2 text-xs font-semibold rounded bg-blue-700 text-white hover:bg-blue-800"
              >
                Save Template
              </button>
            </div>
          </form>
        </div>
      )}
    </div>
  );
};
