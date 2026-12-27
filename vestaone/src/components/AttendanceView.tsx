import React, { useMemo, useState } from 'react';
import { Calendar, CheckCircle2, Clock, Edit3, LogIn, LogOut, X } from 'lucide-react';
import {
  apiFetch,
  formatDuration,
  formatISTTime,
  getTodayISTClient,
} from '../lib/api';
import type {
  AttendanceRecord,
  AttendanceStatus,
  Department,
  Employee,
} from '../types/vesta';

interface AttendanceViewProps {
  currentUser: Employee;
  employees: Employee[];
  departments: Department[];
  records: AttendanceRecord[];
  onRefresh: () => Promise<void>;
}

export const AttendanceView: React.FC<AttendanceViewProps> = ({
  currentUser,
  employees,
  departments,
  records,
  onRefresh,
}) => {
  const today = getTodayISTClient();
  const [selectedDate, setSelectedDate] = useState(today);
  const [deptFilter, setDeptFilter] = useState('all');
  const [calendarEmpId, setCalendarEmpId] = useState(currentUser.id);
  const [tab, setTab] = useState<'daily' | 'monthly'>('daily');
  const [errorMsg, setErrorMsg] = useState<string | null>(null);

  // Manager correction modal
  const [correctModal, setCorrectModal] = useState<{
    employeeId: string;
    date: string;
    status: AttendanceStatus;
    reason: string;
    leaveType: string;
  } | null>(null);

  const canManage = currentUser.roleId !== 'employee';
  const getEmpName = (id: string) => employees.find((e) => e.id === id)?.fullName || id;
  const getDeptName = (id: string | null) =>
    departments.find((d) => d.id === id)?.name || 'Executive Office';

  const myTodayRecord = records.find(
    (r) => r.employeeId === currentUser.id && r.date === today,
  );

  const visibleEmployees = useMemo(() => {
    if (currentUser.roleId === 'employee') {
      return employees.filter((e) => e.id === currentUser.id);
    }
    if (currentUser.roleId === 'hod') {
      return employees.filter((e) => e.departmentId === currentUser.departmentId);
    }
    return employees.filter((e) => deptFilter === 'all' || e.departmentId === deptFilter);
  }, [employees, currentUser, deptFilter]);

  async function handleCheckIn() {
    setErrorMsg(null);
    try {
      await apiFetch('/api/attendance/check-in', { method: 'POST' });
      await onRefresh();
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : 'Check-in failed');
    }
  }

  async function handleCheckOut() {
    setErrorMsg(null);
    try {
      await apiFetch('/api/attendance/check-out', { method: 'POST' });
      await onRefresh();
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : 'Check-out failed');
    }
  }

  async function handleCorrectionSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!correctModal) return;
    setErrorMsg(null);
    try {
      await apiFetch('/api/attendance/correct', {
        method: 'POST',
        body: JSON.stringify(correctModal),
      });
      setCorrectModal(null);
      await onRefresh();
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : 'Correction failed');
    }
  }

  // Monthly calendar days for current month
  const currentMonth = today.slice(0, 7); // YYYY-MM
  const [yearNum, monthNum] = currentMonth.split('-').map(Number);
  const daysInMonth = new Date(yearNum, monthNum, 0).getDate();
  const firstWeekday = new Date(yearNum, monthNum - 1, 1).getDay(); // 0=Sun

  const calendarCells = useMemo(() => {
    const cells: { day: number | null; dateStr: string | null; record?: AttendanceRecord }[] = [];
    for (let i = 0; i < firstWeekday; i += 1) {
      cells.push({ day: null, dateStr: null });
    }
    for (let d = 1; d <= daysInMonth; d += 1) {
      const dateStr = `${currentMonth}-${String(d).padStart(2, '0')}`;
      const record = records.find((r) => r.employeeId === calendarEmpId && r.date === dateStr);
      cells.push({ day: d, dateStr, record });
    }
    return cells;
  }, [firstWeekday, daysInMonth, currentMonth, records, calendarEmpId]);

  return (
    <div className="space-y-6">
      {/* Header & Self Check-in Bar */}
      <div className="flex flex-col lg:flex-row lg:items-center lg:justify-between gap-4">
        <div>
          <h1 className="font-display text-2xl font-bold text-slate-900">
            Attendance Management
          </h1>
          <p className="text-sm text-slate-600 mt-0.5">
            Asia/Kolkata (IST) check-in/check-out records, working durations, and leave tracking
          </p>
        </div>

        <div className="flex items-center gap-1 p-1 bg-slate-100 rounded-lg border border-slate-200 self-start">
          <button
            type="button"
            onClick={() => setTab('daily')}
            className={`px-3 py-1.5 text-xs font-medium rounded-md whitespace-nowrap ${
              tab === 'daily' ? 'bg-white text-slate-900 shadow-sm' : 'text-slate-600'
            }`}
          >
            Daily Attendance
          </button>
          <button
            type="button"
            onClick={() => setTab('monthly')}
            className={`px-3 py-1.5 text-xs font-medium rounded-md whitespace-nowrap ${
              tab === 'monthly' ? 'bg-white text-slate-900 shadow-sm' : 'text-slate-600'
            }`}
          >
            Monthly Calendar
          </button>
        </div>
      </div>

      {errorMsg && (
        <div className="p-3.5 rounded-lg border border-red-200 bg-red-50 text-red-800 text-sm">
          {errorMsg}
        </div>
      )}

      {/* Personal Self Check-in / Check-out Bar */}
      <section className="vesta-surface p-5 flex flex-col sm:flex-row sm:items-center sm:justify-between gap-4">
        <div className="space-y-1">
          <p className="text-xs font-medium text-slate-500">
            My Attendance Today ({today} · IST)
          </p>
          <div className="flex flex-wrap items-center gap-4 text-sm">
            <span className="font-semibold text-slate-900">
              Status: {myTodayRecord ? myTodayRecord.status : 'Not Checked In'}
            </span>
            <span className="font-mono text-xs text-slate-600">
              In: {formatISTTime(myTodayRecord?.checkInTime || null)}
            </span>
            <span className="font-mono text-xs text-slate-600">
              Out: {formatISTTime(myTodayRecord?.checkOutTime || null)}
            </span>
            {myTodayRecord?.workingMinutes ? (
              <span className="font-mono text-xs font-semibold text-emerald-700">
                Duration: {formatDuration(myTodayRecord.workingMinutes)}
              </span>
            ) : null}
          </div>
        </div>
        <div className="flex items-center gap-3 shrink-0">
          <button
            type="button"
            disabled={Boolean(myTodayRecord?.checkInTime)}
            onClick={handleCheckIn}
            className="px-4 py-2 rounded-md bg-blue-700 hover:bg-blue-800 disabled:bg-slate-200 disabled:text-slate-500 text-white text-xs font-semibold inline-flex items-center gap-1.5 whitespace-nowrap"
          >
            <LogIn className="w-3.5 h-3.5" />
            <span>{myTodayRecord?.checkInTime ? 'Checked In' : 'Check In'}</span>
          </button>
          <button
            type="button"
            disabled={!myTodayRecord?.checkInTime || Boolean(myTodayRecord?.checkOutTime)}
            onClick={handleCheckOut}
            className="px-4 py-2 rounded-md border border-slate-300 bg-white hover:bg-slate-50 disabled:bg-slate-100 disabled:text-slate-400 text-slate-800 text-xs font-semibold inline-flex items-center gap-1.5 whitespace-nowrap"
          >
            <LogOut className="w-3.5 h-3.5" />
            <span>{myTodayRecord?.checkOutTime ? 'Checked Out' : 'Check Out'}</span>
          </button>
        </div>
      </section>

      {/* DAILY ATTENDANCE TABLE */}
      {tab === 'daily' && (
        <section className="vesta-surface overflow-hidden">
          <div className="px-5 py-4 border-b border-slate-200 flex flex-wrap items-center justify-between gap-3">
            <div className="flex flex-wrap items-center gap-3">
              <div className="flex items-center gap-2">
                <Calendar className="w-4 h-4 text-slate-500" />
                <input
                  type="date"
                  value={selectedDate}
                  onChange={(e) => setSelectedDate(e.target.value)}
                  aria-label="Select attendance date"
                  className="px-3 py-1.5 text-sm rounded-md border border-slate-300 bg-white font-mono"
                />
              </div>
              {(currentUser.roleId === 'md' || currentUser.roleId === 'gm') && (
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
            <span className="text-xs text-slate-500">
              Showing {visibleEmployees.length} employee(s) for {selectedDate}
            </span>
          </div>
          <div className="overflow-x-auto">
            <table className="vesta-table">
              <thead>
                <tr>
                  <th>Employee ID</th>
                  <th>Employee Name</th>
                  <th>Department</th>
                  <th>Check-In (IST)</th>
                  <th>Check-Out (IST)</th>
                  <th className="text-right">Working Duration</th>
                  <th>Status</th>
                  {canManage && <th className="text-right">Actions</th>}
                </tr>
              </thead>
              <tbody>
                {visibleEmployees.map((emp) => {
                  const rec = records.find(
                    (r) => r.employeeId === emp.id && r.date === selectedDate,
                  );
                  const statusLabel = rec ? rec.status : 'Absent';
                  return (
                    <tr key={emp.id}>
                      <td className="font-mono text-xs font-semibold text-slate-700">{emp.id}</td>
                      <td className="font-semibold text-slate-900">{emp.fullName}</td>
                      <td className="text-slate-700">{getDeptName(emp.departmentId)}</td>
                      <td className="font-mono text-xs text-slate-700">
                        {formatISTTime(rec?.checkInTime || null)}
                      </td>
                      <td className="font-mono text-xs text-slate-700">
                        {formatISTTime(rec?.checkOutTime || null)}
                      </td>
                      <td className="text-right font-mono text-xs tabular-nums text-slate-800">
                        {formatDuration(rec?.workingMinutes || 0)}
                      </td>
                      <td>
                        <span
                          className={`text-xs font-semibold inline-flex items-center gap-1 ${
                            statusLabel === 'Present'
                              ? 'text-emerald-700'
                              : statusLabel === 'On Leave' || statusLabel === 'Half Day'
                                ? 'text-amber-700'
                                : 'text-red-700'
                          }`}
                        >
                          {statusLabel === 'Present' ? (
                            <CheckCircle2 className="w-3.5 h-3.5" />
                          ) : (
                            <Clock className="w-3.5 h-3.5" />
                          )}
                          <span>
                            {statusLabel}
                            {rec?.leaveType ? ` (${rec.leaveType})` : ''}
                          </span>
                        </span>
                      </td>
                      {canManage && (
                        <td className="text-right">
                          <button
                            type="button"
                            onClick={() =>
                              setCorrectModal({
                                employeeId: emp.id,
                                date: selectedDate,
                                status: statusLabel,
                                reason: rec?.correctionReason || '',
                                leaveType: rec?.leaveType || '',
                              })
                            }
                            className="text-xs font-medium text-blue-700 hover:text-blue-800 inline-flex items-center gap-1"
                          >
                            <Edit3 className="w-3.5 h-3.5" />
                            <span>Update</span>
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

      {/* MONTHLY ATTENDANCE CALENDAR */}
      {tab === 'monthly' && (
        <section className="vesta-surface p-5 space-y-4">
          <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
            <div>
              <h2 className="font-display text-base font-semibold text-slate-900">
                Monthly Attendance Calendar ({currentMonth})
              </h2>
              <p className="text-xs text-slate-500 mt-0.5">
                Historical daily presence, leave, and weekly off records
              </p>
            </div>
            {canManage && (
              <select
                value={calendarEmpId}
                onChange={(e) => setCalendarEmpId(e.target.value)}
                aria-label="Select employee for calendar"
                className="px-3 py-1.5 text-sm rounded-md border border-slate-300 bg-white"
              >
                {visibleEmployees.map((e) => (
                  <option key={e.id} value={e.id}>
                    {e.fullName} ({e.id})
                  </option>
                ))}
              </select>
            )}
          </div>

          <div className="grid grid-cols-7 gap-2 text-center text-xs font-semibold text-slate-500">
            {['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'].map((d) => (
              <div key={d} className="py-1">
                {d}
              </div>
            ))}
          </div>
          <div className="grid grid-cols-7 gap-2">
            {calendarCells.map((cell, idx) => {
              if (!cell.day || !cell.dateStr) {
                return <div key={idx} className="h-20 rounded border border-transparent" />;
              }
              const isSunday = new Date(`${cell.dateStr}T00:00:00Z`).getUTCDay() === 0;
              const status = cell.record?.status || (isSunday ? 'Weekly Off' : cell.dateStr > today ? 'Scheduled' : 'No Log');
              const tone =
                status === 'Present'
                  ? 'border-emerald-200 bg-emerald-50/50 text-emerald-800'
                  : status === 'On Leave' || status === 'Half Day'
                    ? 'border-amber-200 bg-amber-50/60 text-amber-800'
                    : status === 'Absent'
                      ? 'border-red-200 bg-red-50/60 text-red-800'
                      : 'border-slate-200 bg-slate-50/60 text-slate-600';
              return (
                <div key={cell.dateStr} className={`h-20 p-2 rounded border text-left flex flex-col justify-between ${tone}`}>
                  <span className="font-mono text-xs font-semibold">{cell.day}</span>
                  <div>
                    <p className="text-xs font-semibold truncate">{status}</p>
                    {cell.record?.workingMinutes ? (
                      <p className="font-mono text-[11px] opacity-80">
                        {formatDuration(cell.record.workingMinutes)}
                      </p>
                    ) : null}
                  </div>
                </div>
              );
            })}
          </div>
        </section>
      )}

      {/* MANAGER ATTENDANCE CORRECTION MODAL */}
      {correctModal && (
        <div className="fixed inset-0 z-50 bg-slate-950/40 flex items-center justify-center p-4">
          <form
            onSubmit={handleCorrectionSubmit}
            className="w-full max-w-md bg-white rounded-lg border border-slate-200 p-6 space-y-4"
          >
            <div className="flex items-center justify-between">
              <h3 className="font-display text-lg font-bold text-slate-900">
                Update Attendance ({getEmpName(correctModal.employeeId)})
              </h3>
              <button type="button" onClick={() => setCorrectModal(null)}>
                <X className="w-4 h-4 text-slate-500" />
              </button>
            </div>
            <p className="text-xs text-slate-600 font-mono">Date: {correctModal.date}</p>
            <div>
              <label className="block text-xs font-medium text-slate-700 mb-1">Status</label>
              <select
                value={correctModal.status}
                onChange={(e) =>
                  setCorrectModal({
                    ...correctModal,
                    status: e.target.value as AttendanceStatus,
                  })
                }
                className="w-full px-3 py-2 text-sm rounded border border-slate-300 bg-white"
              >
                <option value="Present">Present</option>
                <option value="Absent">Absent</option>
                <option value="Half Day">Half Day</option>
                <option value="On Leave">On Leave</option>
                <option value="Holiday">Holiday</option>
                <option value="Weekly Off">Weekly Off</option>
              </select>
            </div>
            {correctModal.status === 'On Leave' && (
              <div>
                <label className="block text-xs font-medium text-slate-700 mb-1">Leave Type</label>
                <input
                  value={correctModal.leaveType}
                  onChange={(e) =>
                    setCorrectModal({ ...correctModal, leaveType: e.target.value })
                  }
                  placeholder="e.g. Casual Leave, Sick Leave"
                  className="w-full px-3 py-2 text-sm rounded border border-slate-300"
                />
              </div>
            )}
            <div>
              <label className="block text-xs font-medium text-slate-700 mb-1">
                Authorization Reason
              </label>
              <input
                required
                value={correctModal.reason}
                onChange={(e) => setCorrectModal({ ...correctModal, reason: e.target.value })}
                placeholder="e.g. Site visit check-in verified by HOD"
                className="w-full px-3 py-2 text-sm rounded border border-slate-300"
              />
            </div>
            <div className="flex justify-end gap-2 pt-2">
              <button
                type="button"
                onClick={() => setCorrectModal(null)}
                className="px-4 py-2 text-xs font-medium rounded border border-slate-300"
              >
                Cancel
              </button>
              <button
                type="submit"
                className="px-4 py-2 text-xs font-semibold rounded bg-blue-700 text-white hover:bg-blue-800"
              >
                Save Correction
              </button>
            </div>
          </form>
        </div>
      )}
    </div>
  );
};
