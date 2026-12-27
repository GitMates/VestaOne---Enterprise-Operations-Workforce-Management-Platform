import React, { useMemo, useState } from 'react';
import {
  ChevronDown,
  ChevronRight,
  Edit3,
  Plus,
  Search,
  UserCheck,
  UserX,
  X,
} from 'lucide-react';
import { apiFetch, getInitials } from '../lib/api';
import type {
  Department,
  Employee,
  RoleDefinition,
  TaskItem,
  Responsibility,
} from '../types/vesta';

interface OrganizationViewProps {
  subView: 'departments' | 'employees' | 'hierarchy';
  currentUser: Employee;
  departments: Department[];
  employees: Employee[];
  roles: RoleDefinition[];
  tasks: TaskItem[];
  responsibilities: Responsibility[];
  onRefresh: () => Promise<void>;
  onChangeSubView: (v: 'departments' | 'employees' | 'hierarchy') => void;
}

export const OrganizationView: React.FC<OrganizationViewProps> = ({
  subView,
  currentUser,
  departments,
  employees,
  roles,
  tasks,
  responsibilities,
  onRefresh,
  onChangeSubView,
}) => {
  const canManageDepts = currentUser.roleId === 'md' || currentUser.roleId === 'gm';
  const canManageEmps = currentUser.roleId === 'md' || currentUser.roleId === 'gm';

  const [search, setSearch] = useState('');
  const [deptFilter, setDeptFilter] = useState('all');
  const [selectedEmp, setSelectedEmp] = useState<Employee | null>(null);

  // Department Modal state
  const [deptModalOpen, setDeptModalOpen] = useState(false);
  const [editingDept, setEditingDept] = useState<Department | null>(null);
  const [deptForm, setDeptForm] = useState({
    name: '',
    code: '',
    headEmployeeId: '',
    description: '',
  });

  // Employee Modal state
  const [empModalOpen, setEmpModalOpen] = useState(false);
  const [editingEmp, setEditingEmp] = useState<Employee | null>(null);
  const [empForm, setEmpForm] = useState({
    fullName: '',
    email: '',
    mobile: '',
    departmentId: '',
    designation: '',
    reportingManagerId: 'VST-002',
    roleId: 'employee',
    joiningDate: '',
    status: 'Active' as 'Active' | 'Inactive',
  });

  const [expandedNodes, setExpandedNodes] = useState<Record<string, boolean>>({
    'VST-001': true,
    'VST-002': true,
    'VST-003': true,
    'VST-004': true,
    'VST-005': true,
    'VST-006': true,
    'VST-007': true,
    'VST-008': true,
  });

  const [actionError, setActionError] = useState<string | null>(null);

  const getEmpName = (id: string | null) =>
    employees.find((e) => e.id === id)?.fullName || 'Unassigned';
  const getDeptName = (id: string | null) =>
    departments.find((d) => d.id === id)?.name || 'Executive Office';
  const getRoleName = (id: string) =>
    roles.find((r) => r.id === id)?.name || id;

  const activeEmployeesCount = employees.filter((e) => e.status === 'Active').length;
  const inactiveEmployeesCount = employees.length - activeEmployeesCount;
  const hodCount = employees.filter((e) => e.roleId === 'hod' && e.status === 'Active').length;

  const filteredEmployees = useMemo(() => {
    return employees.filter((e) => {
      if (currentUser.roleId === 'hod' && e.departmentId !== currentUser.departmentId) {
        return false;
      }
      if (deptFilter !== 'all' && e.departmentId !== deptFilter) return false;
      if (search.trim()) {
        const q = search.toLowerCase();
        return (
          e.fullName.toLowerCase().includes(q) ||
          e.id.toLowerCase().includes(q) ||
          e.email.toLowerCase().includes(q) ||
          e.designation.toLowerCase().includes(q)
        );
      }
      return true;
    });
  }, [employees, currentUser, deptFilter, search]);

  function openCreateDept() {
    setEditingDept(null);
    setDeptForm({ name: '', code: '', headEmployeeId: '', description: '' });
    setActionError(null);
    setDeptModalOpen(true);
  }

  function openEditDept(dept: Department) {
    setEditingDept(dept);
    setDeptForm({
      name: dept.name,
      code: dept.code,
      headEmployeeId: dept.headEmployeeId || '',
      description: dept.description,
    });
    setActionError(null);
    setDeptModalOpen(true);
  }

  async function saveDepartment(e: React.FormEvent) {
    e.preventDefault();
    setActionError(null);
    try {
      if (editingDept) {
        await apiFetch(`/api/departments/${editingDept.id}`, {
          method: 'PATCH',
          body: JSON.stringify({
            name: deptForm.name,
            code: deptForm.code,
            headEmployeeId: deptForm.headEmployeeId || null,
            description: deptForm.description,
          }),
        });
      } else {
        await apiFetch('/api/departments', {
          method: 'POST',
          body: JSON.stringify({
            name: deptForm.name,
            code: deptForm.code,
            headEmployeeId: deptForm.headEmployeeId || null,
            description: deptForm.description,
          }),
        });
      }
      setDeptModalOpen(false);
      await onRefresh();
    } catch (err) {
      setActionError(err instanceof Error ? err.message : 'Failed to save department');
    }
  }

  async function toggleDeptStatus(dept: Department) {
    await apiFetch(`/api/departments/${dept.id}`, {
      method: 'PATCH',
      body: JSON.stringify({ active: !dept.active }),
    });
    await onRefresh();
  }

  function openCreateEmp() {
    setEditingEmp(null);
    setEmpForm({
      fullName: '',
      email: '',
      mobile: '+91 98422 ',
      departmentId: departments[0]?.id || '',
      designation: '',
      reportingManagerId: 'VST-002',
      roleId: 'employee',
      joiningDate: new Date().toISOString().slice(0, 10),
      status: 'Active',
    });
    setActionError(null);
    setEmpModalOpen(true);
  }

  function openEditEmp(emp: Employee) {
    setEditingEmp(emp);
    setEmpForm({
      fullName: emp.fullName,
      email: emp.email,
      mobile: emp.mobile,
      departmentId: emp.departmentId || '',
      designation: emp.designation,
      reportingManagerId: emp.reportingManagerId || '',
      roleId: emp.roleId,
      joiningDate: emp.joiningDate,
      status: emp.status,
    });
    setActionError(null);
    setEmpModalOpen(true);
  }

  async function saveEmployee(e: React.FormEvent) {
    e.preventDefault();
    setActionError(null);
    try {
      const payload = {
        ...empForm,
        departmentId: empForm.departmentId || null,
        reportingManagerId: empForm.reportingManagerId || null,
      };
      if (editingEmp) {
        await apiFetch(`/api/employees/${editingEmp.id}`, {
          method: 'PATCH',
          body: JSON.stringify(payload),
        });
      } else {
        await apiFetch('/api/employees', {
          method: 'POST',
          body: JSON.stringify(payload),
        });
      }
      setEmpModalOpen(false);
      await onRefresh();
    } catch (err) {
      setActionError(err instanceof Error ? err.message : 'Failed to save employee');
    }
  }

  async function toggleEmployeeActive(emp: Employee) {
    await apiFetch(`/api/employees/${emp.id}`, {
      method: 'PATCH',
      body: JSON.stringify({ status: emp.status === 'Active' ? 'Inactive' : 'Active' }),
    });
    await onRefresh();
  }

  function toggleExpand(id: string) {
    setExpandedNodes((prev) => ({ ...prev, [id]: !prev[id] }));
  }

  function renderTreeNode(emp: Employee, depth = 0) {
    const children = employees.filter((e) => {
      if (e.reportingManagerId !== emp.id) return false;
      if (deptFilter !== 'all' && e.roleId !== 'gm' && e.departmentId !== deptFilter) {
        // Check if any descendants match deptFilter
        const hasDescendant = employees.some(
          (d) => d.reportingManagerId === e.id && d.departmentId === deptFilter,
        );
        return hasDescendant;
      }
      return true;
    });
    const isExpanded = expandedNodes[emp.id] ?? true;

    return (
      <div key={emp.id} className={depth > 0 ? 'ml-6 pl-4 border-l border-slate-200 mt-2' : 'mt-2'}>
        <div className="vesta-surface p-3 flex items-center justify-between gap-3 hover:border-blue-400 transition-colors">
          <div className="flex items-center gap-3 min-w-0">
            {children.length > 0 ? (
              <button
                type="button"
                onClick={() => toggleExpand(emp.id)}
                aria-label={isExpanded ? 'Collapse reporting team' : 'Expand reporting team'}
                className="p-1 rounded hover:bg-slate-100 text-slate-600 shrink-0"
              >
                {isExpanded ? <ChevronDown className="w-4 h-4" /> : <ChevronRight className="w-4 h-4" />}
              </button>
            ) : (
              <span className="w-6 shrink-0" />
            )}
            <div className="w-8 h-8 rounded-md bg-slate-900 text-white font-display text-xs font-semibold flex items-center justify-center shrink-0">
              {getInitials(emp.fullName)}
            </div>
            <div className="min-w-0">
              <div className="flex items-center gap-2">
                <button
                  type="button"
                  onClick={() => setSelectedEmp(emp)}
                  className="font-semibold text-sm text-slate-900 hover:text-blue-700 truncate text-left"
                >
                  {emp.fullName}
                </button>
                <span className="font-mono text-xs text-slate-500">{emp.id}</span>
              </div>
              <p className="text-xs text-slate-600 truncate">
                {emp.designation} · {getDeptName(emp.departmentId)} · {getRoleName(emp.roleId)}
              </p>
            </div>
          </div>
          <div className="text-right text-xs text-slate-500 shrink-0 hidden sm:block">
            <span className={emp.status === 'Active' ? 'text-emerald-700 font-medium' : 'text-red-700 font-medium'}>
              {emp.status}
            </span>
            {children.length > 0 && (
              <span className="ml-3 font-mono tabular-nums text-slate-600">
                {children.length} direct
              </span>
            )}
          </div>
        </div>
        {isExpanded && children.length > 0 && (
          <div>{children.map((child) => renderTreeNode(child, depth + 1))}</div>
        )}
      </div>
    );
  }

  return (
    <div className="space-y-6">
      {/* Header + Segmented Sub-Navigation */}
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div>
          <h1 className="font-display text-2xl font-bold text-slate-900">
            Organization &amp; Workforce Structure
          </h1>
          <p className="text-sm text-slate-600 mt-0.5">
            {departments.filter((d) => d.active).length} active departments · {hodCount} HODs ·{' '}
            {activeEmployeesCount} active / {inactiveEmployeesCount} inactive employees
          </p>
        </div>
        <div className="flex items-center gap-1 p-1 bg-slate-100 rounded-lg border border-slate-200 shrink-0">
          {currentUser.roleId !== 'hod' && (
            <button
              type="button"
              onClick={() => onChangeSubView('departments')}
              className={`px-3 py-1.5 text-xs font-medium rounded-md transition-colors whitespace-nowrap ${
                subView === 'departments'
                  ? 'bg-white text-slate-900 shadow-sm'
                  : 'text-slate-600 hover:text-slate-900'
              }`}
            >
              Departments
            </button>
          )}
          <button
            type="button"
            onClick={() => onChangeSubView('employees')}
            className={`px-3 py-1.5 text-xs font-medium rounded-md transition-colors whitespace-nowrap ${
              subView === 'employees'
                ? 'bg-white text-slate-900 shadow-sm'
                : 'text-slate-600 hover:text-slate-900'
            }`}
          >
            {currentUser.roleId === 'hod' ? 'Team Members' : 'Employees'}
          </button>
          <button
            type="button"
            onClick={() => onChangeSubView('hierarchy')}
            className={`px-3 py-1.5 text-xs font-medium rounded-md transition-colors whitespace-nowrap ${
              subView === 'hierarchy'
                ? 'bg-white text-slate-900 shadow-sm'
                : 'text-slate-600 hover:text-slate-900'
            }`}
          >
            Org Hierarchy
          </button>
        </div>
      </div>

      {/* DEPARTMENTS SUB-VIEW */}
      {subView === 'departments' && (
        <section className="vesta-surface overflow-hidden">
          <div className="px-5 py-4 border-b border-slate-200 flex items-center justify-between gap-4">
            <div>
              <h2 className="font-display text-base font-semibold text-slate-900">
                Configurable Departments
              </h2>
              <p className="text-xs text-slate-500 mt-0.5">
                Add, edit, assign heads, or deactivate organizational business units
              </p>
            </div>
            {canManageDepts && (
              <button
                type="button"
                onClick={openCreateDept}
                className="px-3.5 py-2 rounded-md bg-blue-700 hover:bg-blue-800 text-white text-xs font-semibold inline-flex items-center gap-1.5 whitespace-nowrap shrink-0"
              >
                <Plus className="w-3.5 h-3.5" />
                <span>Add Department</span>
              </button>
            )}
          </div>
          <div className="overflow-x-auto">
            <table className="vesta-table">
              <thead>
                <tr>
                  <th>Code</th>
                  <th>Department Name</th>
                  <th>Department Head (HOD)</th>
                  <th className="text-right">Headcount</th>
                  <th>Description</th>
                  <th>Status</th>
                  {canManageDepts && <th className="text-right">Actions</th>}
                </tr>
              </thead>
              <tbody>
                {departments.map((dept) => {
                  const count = employees.filter(
                    (e) => e.departmentId === dept.id && e.status === 'Active',
                  ).length;
                  return (
                    <tr key={dept.id}>
                      <td className="font-mono text-xs font-semibold text-slate-700">{dept.code}</td>
                      <td className="font-semibold text-slate-900">{dept.name}</td>
                      <td className="text-slate-700">{getEmpName(dept.headEmployeeId)}</td>
                      <td className="text-right font-mono tabular-nums text-slate-800">{count}</td>
                      <td className="text-xs text-slate-600 max-w-md">{dept.description}</td>
                      <td>
                        <span
                          className={`text-xs font-semibold ${
                            dept.active ? 'text-emerald-700' : 'text-slate-500'
                          }`}
                        >
                          {dept.active ? 'Active' : 'Inactive'}
                        </span>
                      </td>
                      {canManageDepts && (
                        <td className="text-right whitespace-nowrap">
                          <button
                            type="button"
                            onClick={() => openEditDept(dept)}
                            className="text-xs font-medium text-blue-700 hover:text-blue-800 mr-3"
                          >
                            Edit
                          </button>
                          <button
                            type="button"
                            onClick={() => toggleDeptStatus(dept)}
                            className="text-xs font-medium text-slate-600 hover:text-slate-900"
                          >
                            {dept.active ? 'Deactivate' : 'Activate'}
                          </button>
                        </td>
                      )}
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        </section>
      )}

      {/* EMPLOYEES SUB-VIEW */}
      {subView === 'employees' && (
        <section className="vesta-surface overflow-hidden">
          <div className="px-5 py-4 border-b border-slate-200 flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
            <div className="flex flex-wrap items-center gap-3">
              <div className="relative">
                <Search className="w-4 h-4 text-slate-400 absolute left-3 top-1/2 -translate-y-1/2" />
                <input
                  type="text"
                  value={search}
                  onChange={(e) => setSearch(e.target.value)}
                  placeholder="Search ID, name, designation..."
                  className="pl-9 pr-3 py-1.5 text-sm rounded-md border border-slate-300 bg-white w-64 focus:outline-none focus:ring-2 focus:ring-blue-600"
                />
              </div>
              {currentUser.roleId !== 'hod' && (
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
              )}
            </div>
            {canManageEmps && (
              <button
                type="button"
                onClick={openCreateEmp}
                className="px-3.5 py-2 rounded-md bg-blue-700 hover:bg-blue-800 text-white text-xs font-semibold inline-flex items-center gap-1.5 whitespace-nowrap shrink-0"
              >
                <Plus className="w-3.5 h-3.5" />
                <span>Add Employee</span>
              </button>
            )}
          </div>
          <div className="overflow-x-auto">
            <table className="vesta-table">
              <thead>
                <tr>
                  <th>Employee ID</th>
                  <th>Full Name</th>
                  <th>Department</th>
                  <th>Designation</th>
                  <th>Reporting Manager</th>
                  <th>App Role</th>
                  <th>Status</th>
                  <th className="text-right">Actions</th>
                </tr>
              </thead>
              <tbody>
                {filteredEmployees.map((emp) => (
                  <tr key={emp.id}>
                    <td className="font-mono text-xs font-semibold text-slate-700">{emp.id}</td>
                    <td>
                      <button
                        type="button"
                        onClick={() => setSelectedEmp(emp)}
                        className="font-semibold text-slate-900 hover:text-blue-700 text-left"
                      >
                        {emp.fullName}
                      </button>
                      <div className="text-xs text-slate-500">{emp.email}</div>
                    </td>
                    <td className="text-slate-700">{getDeptName(emp.departmentId)}</td>
                    <td className="text-slate-700">{emp.designation}</td>
                    <td className="text-slate-600">{getEmpName(emp.reportingManagerId)}</td>
                    <td className="text-xs font-medium text-slate-800">{getRoleName(emp.roleId)}</td>
                    <td>
                      <span
                        className={`text-xs font-semibold inline-flex items-center gap-1 ${
                          emp.status === 'Active' ? 'text-emerald-700' : 'text-red-700'
                        }`}
                      >
                        {emp.status === 'Active' ? (
                          <UserCheck className="w-3.5 h-3.5" />
                        ) : (
                          <UserX className="w-3.5 h-3.5" />
                        )}
                        <span>{emp.status}</span>
                      </span>
                    </td>
                    <td className="text-right whitespace-nowrap">
                      <button
                        type="button"
                        onClick={() => setSelectedEmp(emp)}
                        className="text-xs font-medium text-blue-700 hover:text-blue-800 mr-3"
                      >
                        Profile
                      </button>
                      {canManageEmps && (
                        <>
                          <button
                            type="button"
                            onClick={() => openEditEmp(emp)}
                            className="text-xs font-medium text-slate-700 hover:text-slate-900 mr-3"
                          >
                            <Edit3 className="w-3.5 h-3.5 inline mr-1" />
                            Edit
                          </button>
                          <button
                            type="button"
                            onClick={() => toggleEmployeeActive(emp)}
                            className="text-xs font-medium text-slate-600 hover:text-red-700"
                          >
                            {emp.status === 'Active' ? 'Deactivate' : 'Activate'}
                          </button>
                        </>
                      )}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      )}

      {/* HIERARCHY TREE SUB-VIEW */}
      {subView === 'hierarchy' && (
        <section className="vesta-surface p-5">
          <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3 pb-4 border-b border-slate-200">
            <div>
              <h2 className="font-display text-base font-semibold text-slate-900">
                Reporting Hierarchy Tree
              </h2>
              <p className="text-xs text-slate-500 mt-0.5">
                Expand or collapse management layers across MD, GM, HODs, and department staff
              </p>
            </div>
            <select
              value={deptFilter}
              onChange={(e) => setDeptFilter(e.target.value)}
              aria-label="Filter hierarchy by department"
              className="px-3 py-1.5 text-sm rounded-md border border-slate-300 bg-white"
            >
              <option value="all">All Departments</option>
              {departments.map((d) => (
                <option key={d.id} value={d.id}>
                  {d.name}
                </option>
              ))}
            </select>
          </div>
          <div className="pt-2">
            {employees
              .filter((e) => !e.reportingManagerId)
              .map((rootEmp) => renderTreeNode(rootEmp, 0))}
          </div>
        </section>
      )}

      {/* EMPLOYEE PROFILE SLIDE-OVER */}
      {selectedEmp && (
        <div className="fixed inset-0 z-50 bg-slate-950/40 flex justify-end">
          <div className="w-full max-w-lg bg-white h-full overflow-y-auto border-l border-slate-200 p-6 space-y-6">
            <div className="flex items-start justify-between gap-4 pb-4 border-b border-slate-200">
              <div className="flex items-center gap-3">
                <div className="w-11 h-11 rounded-md bg-slate-900 text-white font-display font-bold flex items-center justify-center">
                  {getInitials(selectedEmp.fullName)}
                </div>
                <div>
                  <h3 className="font-display text-lg font-bold text-slate-900">
                    {selectedEmp.fullName}
                  </h3>
                  <p className="text-xs text-slate-600">
                    {selectedEmp.id} · {selectedEmp.designation}
                  </p>
                </div>
              </div>
              <button
                type="button"
                onClick={() => setSelectedEmp(null)}
                aria-label="Close profile"
                className="p-1.5 rounded-md hover:bg-slate-100 text-slate-500"
              >
                <X className="w-4 h-4" />
              </button>
            </div>

            <dl className="grid grid-cols-2 gap-4 text-sm">
              <div>
                <dt className="text-xs text-slate-500">Department</dt>
                <dd className="font-medium text-slate-900 mt-0.5">
                  {getDeptName(selectedEmp.departmentId)}
                </dd>
              </div>
              <div>
                <dt className="text-xs text-slate-500">Application Role</dt>
                <dd className="font-medium text-slate-900 mt-0.5">
                  {getRoleName(selectedEmp.roleId)}
                </dd>
              </div>
              <div>
                <dt className="text-xs text-slate-500">Reporting Manager</dt>
                <dd className="font-medium text-slate-900 mt-0.5">
                  {getEmpName(selectedEmp.reportingManagerId)}
                </dd>
              </div>
              <div>
                <dt className="text-xs text-slate-500">Joining Date</dt>
                <dd className="font-mono text-slate-900 mt-0.5">{selectedEmp.joiningDate}</dd>
              </div>
              <div>
                <dt className="text-xs text-slate-500">Work Email</dt>
                <dd className="text-slate-900 mt-0.5">{selectedEmp.email}</dd>
              </div>
              <div>
                <dt className="text-xs text-slate-500">Mobile</dt>
                <dd className="font-mono text-slate-900 mt-0.5">{selectedEmp.mobile}</dd>
              </div>
            </dl>

            <div className="pt-4 border-t border-slate-200">
              <h4 className="font-display text-sm font-semibold text-slate-900 mb-2">
                Assigned Tasks ({tasks.filter((t) => t.assignedToId === selectedEmp.id).length})
              </h4>
              <div className="space-y-2">
                {tasks
                  .filter((t) => t.assignedToId === selectedEmp.id)
                  .slice(0, 5)
                  .map((t) => (
                    <div key={t.id} className="p-2.5 rounded border border-slate-200 text-xs">
                      <div className="flex justify-between">
                        <span className="font-mono font-semibold text-slate-700">{t.id}</span>
                        <span className="font-medium text-slate-700">{t.status}</span>
                      </div>
                      <p className="font-medium text-slate-900 mt-1">{t.title}</p>
                    </div>
                  ))}
              </div>
            </div>

            <div className="pt-4 border-t border-slate-200">
              <h4 className="font-display text-sm font-semibold text-slate-900 mb-2">
                Assigned R&amp;R Responsibilities (
                {responsibilities.filter((r) => r.assignedEmployeeId === selectedEmp.id).length})
              </h4>
              <div className="space-y-2">
                {responsibilities
                  .filter((r) => r.assignedEmployeeId === selectedEmp.id)
                  .map((r) => (
                    <div key={r.id} className="p-2.5 rounded border border-slate-200 text-xs">
                      <div className="flex justify-between">
                        <span className="font-mono font-semibold text-slate-700">{r.id}</span>
                        <span className="text-slate-600">{r.frequency}</span>
                      </div>
                      <p className="font-medium text-slate-900 mt-1">{r.title}</p>
                    </div>
                  ))}
              </div>
            </div>
          </div>
        </div>
      )}

      {/* DEPARTMENT MODAL */}
      {deptModalOpen && (
        <div className="fixed inset-0 z-50 bg-slate-950/40 flex items-center justify-center p-4">
          <form
            onSubmit={saveDepartment}
            className="w-full max-w-md bg-white rounded-lg border border-slate-200 p-6 space-y-4"
          >
            <div className="flex items-center justify-between">
              <h3 className="font-display text-lg font-bold text-slate-900">
                {editingDept ? 'Edit Department' : 'Create Department'}
              </h3>
              <button type="button" onClick={() => setDeptModalOpen(false)}>
                <X className="w-4 h-4 text-slate-500" />
              </button>
            </div>
            {actionError && <p className="text-xs text-red-700">{actionError}</p>}
            <div className="grid grid-cols-3 gap-3">
              <div className="col-span-2">
                <label className="block text-xs font-medium text-slate-700 mb-1">
                  Department Name
                </label>
                <input
                  required
                  value={deptForm.name}
                  onChange={(e) => setDeptForm({ ...deptForm, name: e.target.value })}
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300"
                />
              </div>
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">Code</label>
                <input
                  required
                  value={deptForm.code}
                  onChange={(e) => setDeptForm({ ...deptForm, code: e.target.value })}
                  placeholder="e.g. LEGAL"
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300"
                />
              </div>
            </div>
            <div>
              <label className="block text-xs font-medium text-slate-700 mb-1">
                Assign Department Head (HOD)
              </label>
              <select
                value={deptForm.headEmployeeId}
                onChange={(e) => setDeptForm({ ...deptForm, headEmployeeId: e.target.value })}
                className="w-full px-3 py-2 text-sm rounded border border-slate-300 bg-white"
              >
                <option value="">Unassigned</option>
                {employees.map((e) => (
                  <option key={e.id} value={e.id}>
                    {e.fullName} ({e.id})
                  </option>
                ))}
              </select>
            </div>
            <div>
              <label className="block text-xs font-medium text-slate-700 mb-1">Description</label>
              <textarea
                rows={3}
                value={deptForm.description}
                onChange={(e) => setDeptForm({ ...deptForm, description: e.target.value })}
                className="w-full px-3 py-2 text-sm rounded border border-slate-300"
              />
            </div>
            <div className="flex justify-end gap-2 pt-2">
              <button
                type="button"
                onClick={() => setDeptModalOpen(false)}
                className="px-4 py-2 text-xs font-medium rounded border border-slate-300 text-slate-700"
              >
                Cancel
              </button>
              <button
                type="submit"
                className="px-4 py-2 text-xs font-semibold rounded bg-blue-700 hover:bg-blue-800 text-white"
              >
                Save Department
              </button>
            </div>
          </form>
        </div>
      )}

      {/* EMPLOYEE MODAL */}
      {empModalOpen && (
        <div className="fixed inset-0 z-50 bg-slate-950/40 flex items-center justify-center p-4">
          <form
            onSubmit={saveEmployee}
            className="w-full max-w-lg bg-white rounded-lg border border-slate-200 p-6 space-y-4 max-h-[90vh] overflow-y-auto"
          >
            <div className="flex items-center justify-between">
              <h3 className="font-display text-lg font-bold text-slate-900">
                {editingEmp ? `Edit Employee (${editingEmp.id})` : 'Add Employee'}
              </h3>
              <button type="button" onClick={() => setEmpModalOpen(false)}>
                <X className="w-4 h-4 text-slate-500" />
              </button>
            </div>
            {actionError && <p className="text-xs text-red-700">{actionError}</p>}
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">Full Name</label>
                <input
                  required
                  value={empForm.fullName}
                  onChange={(e) => setEmpForm({ ...empForm, fullName: e.target.value })}
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300"
                />
              </div>
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">Work Email</label>
                <input
                  type="email"
                  required
                  value={empForm.email}
                  onChange={(e) => setEmpForm({ ...empForm, email: e.target.value })}
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300"
                />
              </div>
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">Mobile Number</label>
                <input
                  required
                  value={empForm.mobile}
                  onChange={(e) => setEmpForm({ ...empForm, mobile: e.target.value })}
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300"
                />
              </div>
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">Designation</label>
                <input
                  required
                  value={empForm.designation}
                  onChange={(e) => setEmpForm({ ...empForm, designation: e.target.value })}
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300"
                />
              </div>
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">Department</label>
                <select
                  value={empForm.departmentId}
                  onChange={(e) => setEmpForm({ ...empForm, departmentId: e.target.value })}
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300 bg-white"
                >
                  <option value="">Executive Office</option>
                  {departments.map((d) => (
                    <option key={d.id} value={d.id}>
                      {d.name}
                    </option>
                  ))}
                </select>
              </div>
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">Application Role</label>
                <select
                  value={empForm.roleId}
                  onChange={(e) => setEmpForm({ ...empForm, roleId: e.target.value })}
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300 bg-white"
                >
                  {roles.map((r) => (
                    <option key={r.id} value={r.id}>
                      {r.name}
                    </option>
                  ))}
                </select>
              </div>
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">
                  Reporting Manager
                </label>
                <select
                  value={empForm.reportingManagerId}
                  onChange={(e) => setEmpForm({ ...empForm, reportingManagerId: e.target.value })}
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300 bg-white"
                >
                  <option value="">None (Top Level)</option>
                  {employees.map((e) => (
                    <option key={e.id} value={e.id}>
                      {e.fullName} ({e.id})
                    </option>
                  ))}
                </select>
              </div>
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">Joining Date</label>
                <input
                  type="date"
                  value={empForm.joiningDate}
                  onChange={(e) => setEmpForm({ ...empForm, joiningDate: e.target.value })}
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300"
                />
              </div>
            </div>
            <div className="flex justify-end gap-2 pt-2">
              <button
                type="button"
                onClick={() => setEmpModalOpen(false)}
                className="px-4 py-2 text-xs font-medium rounded border border-slate-300 text-slate-700"
              >
                Cancel
              </button>
              <button
                type="submit"
                className="px-4 py-2 text-xs font-semibold rounded bg-blue-700 hover:bg-blue-800 text-white"
              >
                Save Employee
              </button>
            </div>
          </form>
        </div>
      )}
    </div>
  );
};
