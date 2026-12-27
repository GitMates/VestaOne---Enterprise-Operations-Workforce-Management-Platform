import crypto from 'crypto';
import express, { type NextFunction, type Request, type Response } from 'express';
import fs from 'fs';
import path from 'path';
import { createServer as createViteServer } from 'vite';
import {
  addAuditLog,
  addNotification,
  canUserViewTask,
  getDb,
  getTodayIST,
  isTaskOverdue,
  runIdempotentChecklistGeneration,
  saveDb,
  userHasPermission,
} from './server/store.ts';
import type {
  AttendanceRecord,
  Department,
  Employee,
  PermissionKey,
  RoleDefinition,
  RRTemplate,
  Responsibility,
  TaskItem,
  TaskStatus,
} from './src/types/vesta.ts';

const app = express();
app.use(express.json({ limit: '4mb' }));

// Session token map: token -> employeeId
const sessions = new Map<string, string>();

interface AuthedRequest extends Request {
  currentUser?: Employee;
}

function sanitizeEmployee(emp: Employee): Omit<Employee, 'password'> {
  const { password: _pwd, ...rest } = emp;
  return rest;
}

function resolveSessionUser(req: AuthedRequest, res: Response, next: NextFunction): void {
  const authHeader = req.headers.authorization;
  const token = authHeader?.startsWith('Bearer ') ? authHeader.slice(7).trim() : null;
  if (!token) {
    res.status(401).json({ error: 'Authentication required' });
    return;
  }
  const empId = sessions.get(token);
  if (!empId) {
    res.status(401).json({ error: 'Invalid or expired session' });
    return;
  }
  const db = getDb();
  const user = db.employees.find((e) => e.id === empId);
  if (!user || user.status !== 'Active') {
    res.status(403).json({ error: 'Account is inactive or missing' });
    return;
  }
  req.currentUser = user;
  next();
}

function requirePermission(perm: PermissionKey) {
  return (req: AuthedRequest, res: Response, next: NextFunction): void => {
    const user = req.currentUser;
    if (!user || !userHasPermission(user, perm)) {
      res.status(403).json({ error: `Permission denied: ${perm}` });
      return;
    }
    next();
  };
}

// ── MODULE 01: AUTHENTICATION ────────────────────────────────────────────────

app.post('/api/auth/login', (req: Request, res: Response) => {
  const { identifier, password, orgSecretCode } = req.body as {
    identifier?: string;
    password?: string;
    orgSecretCode?: string;
  };
  if (!identifier || !password) {
    res.status(400).json({ error: 'Email/Username and password are required' });
    return;
  }
  const db = getDb();
  const needle = identifier.trim().toLowerCase();
  const user = db.employees.find(
    (e) => e.email.toLowerCase() === needle || e.username.toLowerCase() === needle,
  );
  if (!user || user.password !== password) {
    res.status(401).json({ error: 'Invalid credentials. Verify your email/username and password.' });
    return;
  }
  if (user.status !== 'Active') {
    res.status(403).json({ error: 'Your account is deactivated. Contact HR & Admin.' });
    return;
  }

  // Organization Secret Code enforcement:
  // Non-MD personnel strictly require the valid Organization Secret Code configured by MD.
  const activeSecret = (db.settings.orgSecretCode || 'VESTA-2026').trim().toUpperCase();
  if (user.roleId !== 'md') {
    const provided = (orgSecretCode || '').trim().toUpperCase();
    if (!provided || provided !== activeSecret) {
      res.status(401).json({
        error:
          'Invalid or missing Organization Secret Code. Non-MD personnel require the active Organization Secret Code set by the Managing Director.',
      });
      return;
    }
  }

  const token = crypto.randomBytes(24).toString('hex');
  sessions.set(token, user.id);
  const role = db.roles.find((r) => r.id === user.roleId);
  res.json({
    token,
    user: sanitizeEmployee(user),
    role,
  });
});

app.post('/api/auth/demo-login', (req: Request, res: Response) => {
  const { employeeId } = req.body as { employeeId?: string };
  const db = getDb();
  const user = db.employees.find((e) => e.id === employeeId);
  if (!user || user.status !== 'Active') {
    res.status(404).json({ error: 'Active demo user not found' });
    return;
  }
  const token = crypto.randomBytes(24).toString('hex');
  sessions.set(token, user.id);
  const role = db.roles.find((r) => r.id === user.roleId);
  res.json({
    token,
    user: sanitizeEmployee(user),
    role,
  });
});

app.post('/api/auth/forgot-password', (req: Request, res: Response) => {
  const { identifier } = req.body as { identifier?: string };
  if (!identifier) {
    res.status(400).json({ error: 'Please enter your work email or username.' });
    return;
  }
  res.json({
    message: 'Password reset instructions have been logged with HR & Admin (Coimbatore Operations).',
  });
});

app.get('/api/auth/me', resolveSessionUser, (req: AuthedRequest, res: Response) => {
  const db = getDb();
  const user = req.currentUser!;
  const role = db.roles.find((r) => r.id === user.roleId);
  res.json({
    user: sanitizeEmployee(user),
    role,
    settings: db.settings,
  });
});

app.post('/api/auth/logout', (req: Request, res: Response) => {
  const authHeader = req.headers.authorization;
  const token = authHeader?.startsWith('Bearer ') ? authHeader.slice(7).trim() : null;
  if (token) sessions.delete(token);
  res.json({ ok: true });
});

// ── MODULE 04: ROLE-BASED DASHBOARD ──────────────────────────────────────────

app.get('/api/dashboard', resolveSessionUser, (req: AuthedRequest, res: Response) => {
  const db = getDb();
  const user = req.currentUser!;
  const today = getTodayIST();

  const visibleTasks = db.tasks.filter((t) => canUserViewTask(user, t));
  const activeDepts = db.departments.filter((d) => d.active);
  const activeEmps = db.employees.filter((e) => e.status === 'Active');

  const todayAttendance = db.attendanceRecords.filter((a) => a.date === today);
  const presentToday = todayAttendance.filter((a) => a.status === 'Present').length;
  const halfDayToday = todayAttendance.filter((a) => a.status === 'Half Day').length;
  const onLeaveToday = todayAttendance.filter((a) => a.status === 'On Leave').length;
  const absentToday = Math.max(0, activeEmps.length - presentToday - halfDayToday - onLeaveToday);
  const attendanceRate = activeEmps.length
    ? Math.round(((presentToday + halfDayToday * 0.5) / activeEmps.length) * 100)
    : 0;

  const completedTasks = visibleTasks.filter((t) => t.status === 'Completed');
  const overdueTasks = visibleTasks.filter((t) => isTaskOverdue(t, today));
  const pendingTasks = visibleTasks.filter(
    (t) => t.status !== 'Completed' && t.status !== 'Cancelled',
  );

  // Scoped checklists
  const relevantChecklists =
    user.roleId === 'md' || user.roleId === 'gm'
      ? db.checklistInstances
      : user.roleId === 'hod'
        ? db.checklistInstances.filter((c) => c.departmentId === user.departmentId)
        : db.checklistInstances.filter((c) => c.assignedEmployeeId === user.id);

  const totalChecklistItems = relevantChecklists.reduce((acc, c) => acc + c.items.length, 0);
  const completedChecklistItems = relevantChecklists.reduce(
    (acc, c) => acc + c.items.filter((i) => i.completed).length,
    0,
  );
  const rrRate = totalChecklistItems
    ? Math.round((completedChecklistItems / totalChecklistItems) * 100)
    : 0;

  const deptScope =
    user.roleId === 'hod'
      ? activeDepts.filter((d) => d.id === user.departmentId)
      : activeDepts;

  const departmentPerformance = deptScope.map((dept) => {
    const deptTasks = visibleTasks.filter((t) => t.departmentId === dept.id);
    const deptCompleted = deptTasks.filter((t) => t.status === 'Completed').length;
    const deptOverdue = deptTasks.filter((t) => isTaskOverdue(t, today)).length;
    const deptPending = deptTasks.filter(
      (t) => t.status !== 'Completed' && t.status !== 'Cancelled',
    ).length;

    const deptChecks = db.checklistInstances.filter((c) => c.departmentId === dept.id);
    const cTotal = deptChecks.reduce((s, c) => s + c.items.length, 0);
    const cDone = deptChecks.reduce((s, c) => s + c.items.filter((i) => i.completed).length, 0);
    const deptRrRate = cTotal ? Math.round((cDone / cTotal) * 100) : 0;

    const deptEmps = activeEmps.filter((e) => e.departmentId === dept.id);
    const deptPresent = todayAttendance.filter(
      (a) => a.departmentId === dept.id && (a.status === 'Present' || a.status === 'Half Day'),
    ).length;
    const deptAttRate = deptEmps.length ? Math.round((deptPresent / deptEmps.length) * 100) : 0;
    const mgr = db.employees.find((e) => e.id === dept.headEmployeeId);

    return {
      departmentId: dept.id,
      departmentName: dept.name,
      managerName: mgr ? mgr.fullName : 'Unassigned',
      totalTasks: deptTasks.length,
      completedTasks: deptCompleted,
      pendingTasks: deptPending,
      overdueTasks: deptOverdue,
      rrCompletionRate: deptRrRate,
      attendanceRate: deptAttRate,
    };
  });

  let cards = [];
  if (user.roleId === 'md') {
    cards = [
      { label: 'Total Departments', value: activeDepts.length, subtext: 'All Coimbatore business units', tone: 'neutral' },
      { label: 'Total Employees', value: activeEmps.length, subtext: `${db.employees.filter((e) => e.roleId === 'hod').length} HODs active`, tone: 'neutral' },
      { label: 'Active Tasks', value: pendingTasks.length, subtext: `${visibleTasks.filter((t) => t.visibility === 'MD-private').length} MD-private`, tone: 'neutral' },
      { label: 'Completed Tasks', value: completedTasks.length, subtext: `${visibleTasks.length} total visible`, tone: 'success' },
      { label: 'Overdue Tasks', value: overdueTasks.length, subtext: overdueTasks.length > 0 ? 'Requires follow-up' : 'All on schedule', tone: overdueTasks.length > 0 ? 'danger' : 'success' },
      { label: 'R&R Compliance', value: `${rrRate}%`, subtext: `${completedChecklistItems}/${totalChecklistItems} items done`, tone: rrRate >= 75 ? 'success' : 'warning' },
      { label: "Today's Attendance", value: `${attendanceRate}%`, subtext: `${presentToday} present · ${onLeaveToday} leave`, tone: 'neutral' },
    ];
  } else if (user.roleId === 'gm') {
    cards = [
      { label: 'Active Departments', value: activeDepts.length, subtext: 'Cross-functional oversight', tone: 'neutral' },
      { label: 'Department HODs', value: db.employees.filter((e) => e.roleId === 'hod' && e.status === 'Active').length, subtext: `${activeEmps.length} total staff`, tone: 'neutral' },
      { label: 'Tasks Assigned', value: visibleTasks.length, subtext: `${pendingTasks.length} open`, tone: 'neutral' },
      { label: 'Tasks Completed', value: completedTasks.length, subtext: 'Verified deliverables', tone: 'success' },
      { label: 'Tasks Overdue', value: overdueTasks.length, subtext: 'Escalation watch', tone: overdueTasks.length > 0 ? 'danger' : 'success' },
      { label: 'R&R Compliance', value: `${rrRate}%`, subtext: 'Recurring checklists', tone: rrRate >= 75 ? 'success' : 'warning' },
      { label: 'Attendance Today', value: `${attendanceRate}%`, subtext: `${presentToday} checked in`, tone: 'neutral' },
    ];
  } else if (user.roleId === 'hod') {
    const myTasks = visibleTasks.filter((t) => t.assignedToId === user.id);
    const teamTasks = visibleTasks.filter((t) => t.departmentId === user.departmentId);
    const deptEmps = activeEmps.filter((e) => e.departmentId === user.departmentId);
    const deptPresent = todayAttendance.filter(
      (a) => a.departmentId === user.departmentId && a.status === 'Present',
    ).length;
    cards = [
      { label: 'My Assigned Tasks', value: myTasks.length, subtext: `${myTasks.filter((t) => t.status !== 'Completed').length} pending`, tone: 'neutral' },
      { label: 'Department Tasks', value: teamTasks.length, subtext: `${teamTasks.filter((t) => t.status === 'Completed').length} completed`, tone: 'success' },
      { label: 'Department Overdue', value: teamTasks.filter((t) => isTaskOverdue(t, today)).length, subtext: 'Needs escalation', tone: teamTasks.some((t) => isTaskOverdue(t, today)) ? 'danger' : 'success' },
      { label: 'Dept R&R Completion', value: `${rrRate}%`, subtext: `${relevantChecklists.length} active cycles`, tone: rrRate >= 75 ? 'success' : 'warning' },
      { label: 'Team Attendance', value: `${deptPresent}/${deptEmps.length}`, subtext: 'Present today', tone: 'neutral' },
    ];
  } else {
    const myTasks = visibleTasks.filter((t) => t.assignedToId === user.id);
    const myCompleted = myTasks.filter((t) => t.status === 'Completed').length;
    const myPending = myTasks.filter((t) => t.status !== 'Completed' && t.status !== 'Cancelled').length;
    const myOverdue = myTasks.filter((t) => isTaskOverdue(t, today)).length;
    const myTodayAtt = todayAttendance.find((a) => a.employeeId === user.id);
    const myDailyChecks = relevantChecklists.filter((c) => c.periodKey === today);
    const myDailyDone = myDailyChecks.filter((c) => c.status === 'Completed').length;
    cards = [
      { label: 'My Total Tasks', value: myTasks.length, subtext: `${myPending} active`, tone: 'neutral' },
      { label: 'Pending Tasks', value: myPending, subtext: `${myPending - myOverdue} on schedule`, tone: myPending > 0 ? 'warning' : 'neutral' },
      { label: 'Completed Tasks', value: myCompleted, subtext: 'All-time delivered', tone: 'success' },
      { label: 'Overdue Tasks', value: myOverdue, subtext: myOverdue ? 'Due date passed' : 'On track', tone: myOverdue ? 'danger' : 'success' },
      { label: "Today's R&R Checklist", value: `${myDailyDone}/${myDailyChecks.length}`, subtext: `${rrRate}% items completed`, tone: 'neutral' },
      { label: 'Attendance Status', value: myTodayAtt ? (myTodayAtt.checkOutTime ? 'Checked Out' : myTodayAtt.status) : 'Not Checked In', subtext: today, tone: myTodayAtt ? 'success' : 'warning' },
    ];
  }

  res.json({
    role: user.roleId,
    cards,
    departmentPerformance,
    recentTasks: visibleTasks.slice(0, 6),
    overdueTasks,
    recentActivity: db.auditLogs.slice(0, 8),
    attendanceSummary: {
      present: presentToday,
      absent: absentToday,
      onLeave: onLeaveToday,
      halfDay: halfDayToday,
      totalActive: activeEmps.length,
      rate: attendanceRate,
    },
  });
});

// ── MODULE 02: ORGANIZATION (DEPARTMENTS & EMPLOYEES) ────────────────────────

app.get('/api/departments', resolveSessionUser, (_req: AuthedRequest, res: Response) => {
  const db = getDb();
  res.json({ departments: db.departments });
});

app.post(
  '/api/departments',
  resolveSessionUser,
  requirePermission('departments:manage'),
  (req: AuthedRequest, res: Response) => {
    const db = getDb();
    const { name, code, headEmployeeId, description } = req.body as Partial<Department>;
    if (!name || !code) {
      res.status(400).json({ error: 'Department name and code are required' });
      return;
    }
    const now = new Date().toISOString();
    const dept: Department = {
      id: `dept-${code.toLowerCase().replace(/[^a-z0-9]/g, '')}-${Date.now().toString().slice(-4)}`,
      code: code.toUpperCase().trim(),
      name: name.trim(),
      headEmployeeId: headEmployeeId || null,
      description: description?.trim() || '',
      active: true,
      createdAt: now,
      updatedAt: now,
    };
    db.departments.push(dept);
    addAuditLog(req.currentUser!.id, 'Department Created', 'department', dept.id, null, dept.name);
    saveDb();
    res.status(201).json({ department: dept });
  },
);

app.patch(
  '/api/departments/:id',
  resolveSessionUser,
  requirePermission('departments:manage'),
  (req: AuthedRequest, res: Response) => {
    const db = getDb();
    const dept = db.departments.find((d) => d.id === req.params.id);
    if (!dept) {
      res.status(404).json({ error: 'Department not found' });
      return;
    }
    const prev = `${dept.name} (${dept.active ? 'Active' : 'Inactive'})`;
    const { name, code, headEmployeeId, description, active } = req.body as Partial<Department>;
    if (name !== undefined) dept.name = name.trim();
    if (code !== undefined) dept.code = code.toUpperCase().trim();
    if (headEmployeeId !== undefined) dept.headEmployeeId = headEmployeeId;
    if (description !== undefined) dept.description = description;
    if (active !== undefined) dept.active = active;
    dept.updatedAt = new Date().toISOString();

    addAuditLog(
      req.currentUser!.id,
      'Department Updated',
      'department',
      dept.id,
      prev,
      `${dept.name} (${dept.active ? 'Active' : 'Inactive'})`,
    );
    saveDb();
    res.json({ department: dept });
  },
);

app.get('/api/employees', resolveSessionUser, (_req: AuthedRequest, res: Response) => {
  const db = getDb();
  res.json({ employees: db.employees.map(sanitizeEmployee) });
});

app.post(
  '/api/employees',
  resolveSessionUser,
  requirePermission('employees:manage'),
  (req: AuthedRequest, res: Response) => {
    const db = getDb();
    const body = req.body as Partial<Employee>;
    if (!body.fullName || !body.email || !body.designation || !body.roleId) {
      res.status(400).json({ error: 'Full name, email, designation, and role are required' });
      return;
    }
    const exists = db.employees.some(
      (e) => e.email.toLowerCase() === body.email!.trim().toLowerCase(),
    );
    if (exists) {
      res.status(409).json({ error: 'An employee with this email already exists' });
      return;
    }
    db.counters.employeeSeq += 1;
    const empId = `VST-${String(db.counters.employeeSeq).padStart(3, '0')}`;
    const newEmp: Employee = {
      id: empId,
      fullName: body.fullName.trim(),
      email: body.email.trim().toLowerCase(),
      username: body.username?.trim() || body.email.split('@')[0],
      mobile: body.mobile?.trim() || '+91 98422 00000',
      departmentId: body.departmentId || null,
      designation: body.designation.trim(),
      reportingManagerId: body.reportingManagerId || 'VST-002',
      roleId: body.roleId,
      joiningDate: body.joiningDate || getTodayIST(),
      status: body.status || 'Active',
      password: body.password || 'vesta123',
    };
    db.employees.push(newEmp);
    addAuditLog(req.currentUser!.id, 'Employee Created', 'employee', empId, null, `${newEmp.fullName} (${newEmp.roleId})`);
    saveDb();
    res.status(201).json({ employee: sanitizeEmployee(newEmp) });
  },
);

app.patch(
  '/api/employees/:id',
  resolveSessionUser,
  requirePermission('employees:manage'),
  (req: AuthedRequest, res: Response) => {
    const db = getDb();
    const emp = db.employees.find((e) => e.id === req.params.id);
    if (!emp) {
      res.status(404).json({ error: 'Employee not found' });
      return;
    }
    const prev = `${emp.designation} · ${emp.roleId} · ${emp.status}`;
    const body = req.body as Partial<Employee>;
    if (body.fullName !== undefined) emp.fullName = body.fullName.trim();
    if (body.email !== undefined) emp.email = body.email.trim().toLowerCase();
    if (body.mobile !== undefined) emp.mobile = body.mobile.trim();
    if (body.departmentId !== undefined) emp.departmentId = body.departmentId;
    if (body.designation !== undefined) emp.designation = body.designation.trim();
    if (body.reportingManagerId !== undefined) emp.reportingManagerId = body.reportingManagerId;
    if (body.roleId !== undefined) emp.roleId = body.roleId;
    if (body.status !== undefined) emp.status = body.status;
    if (body.password) emp.password = body.password;

    addAuditLog(
      req.currentUser!.id,
      'Employee Updated',
      'employee',
      emp.id,
      prev,
      `${emp.designation} · ${emp.roleId} · ${emp.status}`,
    );
    saveDb();
    res.json({ employee: sanitizeEmployee(emp) });
  },
);

// ── MODULE 03: ROLES & PERMISSIONS ───────────────────────────────────────────

app.get('/api/roles', resolveSessionUser, (_req: AuthedRequest, res: Response) => {
  const db = getDb();
  res.json({ roles: db.roles });
});

app.post(
  '/api/roles',
  resolveSessionUser,
  requirePermission('roles:manage'),
  (req: AuthedRequest, res: Response) => {
    const db = getDb();
    const { name, description, permissions } = req.body as Partial<RoleDefinition>;
    if (!name) {
      res.status(400).json({ error: 'Role name is required' });
      return;
    }
    const id = name.toLowerCase().replace(/[^a-z0-9]+/g, '_');
    if (db.roles.some((r) => r.id === id)) {
      res.status(409).json({ error: 'Role already exists' });
      return;
    }
    const role: RoleDefinition = {
      id,
      name: name.trim(),
      description: description?.trim() || '',
      permissions: permissions || ['dashboard:view'],
      isSystem: false,
    };
    db.roles.push(role);
    addAuditLog(req.currentUser!.id, 'Role Created', 'role', role.id, null, role.name);
    saveDb();
    res.status(201).json({ role });
  },
);

app.patch(
  '/api/roles/:id',
  resolveSessionUser,
  requirePermission('roles:manage'),
  (req: AuthedRequest, res: Response) => {
    const db = getDb();
    const role = db.roles.find((r) => r.id === req.params.id);
    if (!role) {
      res.status(404).json({ error: 'Role not found' });
      return;
    }
    const prevCount = role.permissions.length;
    const { name, description, permissions } = req.body as Partial<RoleDefinition>;
    if (name !== undefined && !role.isSystem) role.name = name.trim();
    if (description !== undefined) role.description = description;
    if (Array.isArray(permissions)) role.permissions = permissions;

    addAuditLog(
      req.currentUser!.id,
      'Permissions Updated',
      'role',
      role.id,
      `${prevCount} permissions`,
      `${role.permissions.length} permissions`,
    );
    saveDb();
    res.json({ role });
  },
);

// ── MODULE 05: TASK MANAGEMENT (WITH STRICT MD-PRIVATE BACKEND ISOLATION) ───

app.get('/api/tasks', resolveSessionUser, (req: AuthedRequest, res: Response) => {
  const db = getDb();
  const user = req.currentUser!;
  const today = getTodayIST();
  const { scope, departmentId, status, priority, search, overdueOnly } = req.query as Record<
    string,
    string | undefined
  >;

  let list = db.tasks.filter((t) => canUserViewTask(user, t));

  if (scope === 'my') {
    list = list.filter((t) => t.assignedToId === user.id);
  } else if (scope === 'team') {
    list = list.filter((t) => t.departmentId === user.departmentId);
  } else if (scope === 'md-private') {
    if (user.roleId !== 'md') {
      res.status(403).json({ error: 'MD-private tasks are restricted to the Managing Director.' });
      return;
    }
    list = list.filter((t) => t.visibility === 'MD-private');
  }

  if (departmentId && departmentId !== 'all') {
    list = list.filter((t) => t.departmentId === departmentId);
  }
  if (status && status !== 'all') {
    list = list.filter((t) => t.status === status);
  }
  if (priority && priority !== 'all') {
    list = list.filter((t) => t.priority === priority);
  }
  if (overdueOnly === 'true') {
    list = list.filter((t) => isTaskOverdue(t, today));
  }
  if (search) {
    const q = search.toLowerCase();
    list = list.filter(
      (t) =>
        t.id.toLowerCase().includes(q) ||
        t.title.toLowerCase().includes(q) ||
        t.projectReference.toLowerCase().includes(q),
    );
  }

  res.json({ tasks: list });
});

app.get('/api/tasks/:id', resolveSessionUser, (req: AuthedRequest, res: Response) => {
  const db = getDb();
  const user = req.currentUser!;
  const task = db.tasks.find((t) => t.id === req.params.id);
  if (!task || !canUserViewTask(user, task)) {
    res.status(404).json({ error: 'Task not found or access restricted' });
    return;
  }
  res.json({ task });
});

app.post(
  '/api/tasks',
  resolveSessionUser,
  requirePermission('tasks:create'),
  (req: AuthedRequest, res: Response) => {
    const db = getDb();
    const user = req.currentUser!;
    const body = req.body as Partial<TaskItem> & { checklistLabels?: string[] };

    if (!body.title || !body.departmentId || !body.assignedToId || !body.dueDate) {
      res.status(400).json({ error: 'Title, department, assignee, and due date are required' });
      return;
    }
    if (body.visibility === 'MD-private' && user.roleId !== 'md') {
      res.status(403).json({ error: 'Only the Managing Director can create MD-private tasks.' });
      return;
    }
    if (user.roleId === 'hod' && body.departmentId !== user.departmentId) {
      res.status(403).json({ error: 'Department managers can only assign tasks within their department.' });
      return;
    }

    db.counters.taskSeq += 1;
    const taskId = `TSK-${db.counters.taskSeq}`;
    const now = new Date().toISOString();
    const today = getTodayIST();

    const checklist = (body.checklistLabels || [])
      .map((l) => l.trim())
      .filter(Boolean)
      .map((label, idx) => ({
        id: `chk-${Date.now()}-${idx}`,
        label,
        completed: false,
        completedAt: null,
      }));

    const task: TaskItem = {
      id: taskId,
      title: body.title.trim(),
      description: body.description?.trim() || '',
      departmentId: body.departmentId,
      relatedDepartmentId: body.relatedDepartmentId || null,
      assignedById: user.id,
      assignedToId: body.assignedToId,
      reviewerId: body.reviewerId || (db.settings.taskDefaults.requireReview ? user.id : null),
      priority: body.priority || db.settings.taskDefaults.defaultPriority,
      startDate: body.startDate || today,
      dueDate: body.dueDate,
      status: 'Assigned',
      visibility: body.visibility || db.settings.taskDefaults.defaultVisibility,
      projectReference: body.projectReference?.trim() || 'General Operations',
      parentTaskId: body.parentTaskId || null,
      recurrence: body.recurrence || 'One-time',
      remarks: body.remarks?.trim() || '',
      checklist,
      attachments: [],
      comments: [],
      activityLogs: [
        {
          id: `act-${Date.now()}`,
          userId: user.id,
          action: 'Task created',
          detail: `Assigned to ${body.assignedToId} (${body.visibility || db.settings.taskDefaults.defaultVisibility})`,
          timestamp: now,
        },
      ],
      createdAt: today,
      updatedAt: today,
      completedAt: null,
    };

    db.tasks.unshift(task);
    addNotification(
      task.assignedToId,
      'New Task Assigned',
      `${task.id}: ${task.title} (Due ${task.dueDate})`,
      'Tasks',
      'task',
      task.id,
    );
    addAuditLog(user.id, 'Task Created', 'task', task.id, null, `${task.title} -> ${task.assignedToId}`);
    saveDb();
    res.status(201).json({ task });
  },
);

app.patch('/api/tasks/:id', resolveSessionUser, (req: AuthedRequest, res: Response) => {
  const db = getDb();
  const user = req.currentUser!;
  const task = db.tasks.find((t) => t.id === req.params.id);
  if (!task || !canUserViewTask(user, task)) {
    res.status(404).json({ error: 'Task not found or access restricted' });
    return;
  }

  const body = req.body as {
    status?: TaskStatus;
    remarks?: string;
    toggleChecklistItemId?: string;
    newComment?: string;
    newAttachmentName?: string;
    assignedToId?: string;
  };
  const now = new Date().toISOString();
  const today = getTodayIST();

  if (body.status && body.status !== task.status) {
    const prev = task.status;
    task.status = body.status;
    if (body.status === 'Completed') {
      task.completedAt = now;
    } else if (prev === 'Completed') {
      task.completedAt = null;
    }
    task.activityLogs.unshift({
      id: `act-${Date.now()}`,
      userId: user.id,
      action: 'Status updated',
      detail: `${prev} -> ${body.status}`,
      timestamp: now,
    });
    addAuditLog(user.id, 'Task Status Updated', 'task', task.id, prev, body.status);
    if (task.assignedById !== user.id) {
      addNotification(
        task.assignedById,
        `Task ${body.status}`,
        `${task.id}: ${task.title} moved to ${body.status} by ${user.fullName}.`,
        'Tasks',
        'task',
        task.id,
      );
    }
  }

  if (body.toggleChecklistItemId) {
    const item = task.checklist.find((c) => c.id === body.toggleChecklistItemId);
    if (item) {
      item.completed = !item.completed;
      item.completedAt = item.completed ? now : null;
      task.activityLogs.unshift({
        id: `act-${Date.now()}-chk`,
        userId: user.id,
        action: item.completed ? 'Checklist item completed' : 'Checklist item unchecked',
        detail: item.label,
        timestamp: now,
      });
    }
  }

  if (body.newComment?.trim()) {
    task.comments.push({
      id: `cmt-${Date.now()}`,
      authorId: user.id,
      text: body.newComment.trim(),
      createdAt: now,
    });
    task.activityLogs.unshift({
      id: `act-${Date.now()}-cmt`,
      userId: user.id,
      action: 'Comment added',
      detail: body.newComment.trim().slice(0, 80),
      timestamp: now,
    });
  }

  if (body.newAttachmentName?.trim()) {
    task.attachments.push({
      id: `att-${Date.now()}`,
      name: body.newAttachmentName.trim(),
      size: '1.2 MB',
      uploadedBy: user.id,
      uploadedAt: now,
    });
    task.activityLogs.unshift({
      id: `act-${Date.now()}-att`,
      userId: user.id,
      action: 'Attachment uploaded',
      detail: body.newAttachmentName.trim(),
      timestamp: now,
    });
  }

  if (body.remarks !== undefined) {
    task.remarks = body.remarks;
  }

  if (body.assignedToId && body.assignedToId !== task.assignedToId && userHasPermission(user, 'tasks:assign')) {
    const prevAssignee = task.assignedToId;
    task.assignedToId = body.assignedToId;
    task.activityLogs.unshift({
      id: `act-${Date.now()}-asn`,
      userId: user.id,
      action: 'Task reassigned',
      detail: `${prevAssignee} -> ${body.assignedToId}`,
      timestamp: now,
    });
    addNotification(
      task.assignedToId,
      'Task Reassigned to You',
      `${task.id}: ${task.title}`,
      'Tasks',
      'task',
      task.id,
    );
  }

  task.updatedAt = today;
  saveDb();
  res.json({ task });
});

// ── MODULE 06: ROLES & RESPONSIBILITIES (R&R) & RECURRING CHECKLISTS ─────────

app.get('/api/rr/overview', resolveSessionUser, (req: AuthedRequest, res: Response) => {
  const db = getDb();
  const user = req.currentUser!;
  const isOrgWide = user.roleId === 'md' || user.roleId === 'gm';

  const templates = isOrgWide
    ? db.rrTemplates
    : db.rrTemplates.filter((t) => t.departmentId === user.departmentId);

  const responsibilities = isOrgWide
    ? db.responsibilities
    : user.roleId === 'hod'
      ? db.responsibilities.filter((r) => r.departmentId === user.departmentId)
      : db.responsibilities.filter((r) => r.assignedEmployeeId === user.id);

  const checklists = isOrgWide
    ? db.checklistInstances
    : user.roleId === 'hod'
      ? db.checklistInstances.filter((c) => c.departmentId === user.departmentId)
      : db.checklistInstances.filter((c) => c.assignedEmployeeId === user.id);

  res.json({ templates, responsibilities, checklists });
});

app.post(
  '/api/rr/templates',
  resolveSessionUser,
  requirePermission('rr:manage'),
  (req: AuthedRequest, res: Response) => {
    const db = getDb();
    const body = req.body as Partial<RRTemplate>;
    if (!body.title || !body.departmentId || !body.frequency) {
      res.status(400).json({ error: 'Title, department, and frequency are required' });
      return;
    }
    const tpl: RRTemplate = {
      id: `TPL-${Date.now().toString().slice(-5)}`,
      title: body.title.trim(),
      description: body.description?.trim() || '',
      departmentId: body.departmentId,
      frequency: body.frequency,
      checklistItems: (body.checklistItems || []).filter((x) => x.trim().length > 0),
      active: true,
    };
    db.rrTemplates.unshift(tpl);
    addAuditLog(req.currentUser!.id, 'R&R Template Created', 'rr_template', tpl.id, null, tpl.title);
    saveDb();
    res.status(201).json({ template: tpl });
  },
);

app.post(
  '/api/rr/responsibilities',
  resolveSessionUser,
  requirePermission('rr:manage'),
  (req: AuthedRequest, res: Response) => {
    const db = getDb();
    const body = req.body as Partial<Responsibility> & { itemLabels?: string[] };
    if (!body.title || !body.departmentId || !body.assignedEmployeeId || !body.frequency) {
      res.status(400).json({ error: 'Title, department, assignee, and frequency are required' });
      return;
    }
    db.counters.rrSeq += 1;
    const id = `RR-${db.counters.rrSeq}`;
    const today = getTodayIST();
    const assignee = db.employees.find((e) => e.id === body.assignedEmployeeId);

    const resp: Responsibility = {
      id,
      templateId: body.templateId || null,
      title: body.title.trim(),
      description: body.description?.trim() || '',
      departmentId: body.departmentId,
      assignedRoleId: assignee?.roleId || 'employee',
      assignedEmployeeId: body.assignedEmployeeId,
      reviewerId: body.reviewerId || req.currentUser!.id,
      frequency: body.frequency,
      effectiveStartDate: body.effectiveStartDate || today,
      endDate: body.endDate || null,
      checklistItems: (body.itemLabels || [])
        .map((l) => l.trim())
        .filter(Boolean)
        .map((label, idx) => ({ id: `ri-${Date.now()}-${idx}`, label })),
      status: 'Active',
      createdAt: today,
    };

    db.responsibilities.unshift(resp);
    addNotification(
      resp.assignedEmployeeId,
      'New R&R Responsibility Assigned',
      `${resp.id}: ${resp.title} (${resp.frequency})`,
      'R&R',
      'responsibility',
      resp.id,
    );
    addAuditLog(req.currentUser!.id, 'Responsibility Assigned', 'responsibility', resp.id, null, `${resp.title} -> ${resp.assignedEmployeeId}`);
    runIdempotentChecklistGeneration(today);
    saveDb();
    res.status(201).json({ responsibility: resp });
  },
);

app.post(
  '/api/rr/checklists/generate',
  resolveSessionUser,
  requirePermission('rr:manage'),
  (req: AuthedRequest, res: Response) => {
    const targetDate = (req.body as { date?: string }).date || getTodayIST();
    const result = runIdempotentChecklistGeneration(targetDate);
    addAuditLog(
      req.currentUser!.id,
      'Recurring Checklists Generated',
      'checklist_batch',
      targetDate,
      null,
      `${result.createdCount} new instances created (idempotent)`,
    );
    res.json(result);
  },
);

app.patch('/api/rr/checklists/:id', resolveSessionUser, (req: AuthedRequest, res: Response) => {
  const db = getDb();
  const user = req.currentUser!;
  const inst = db.checklistInstances.find((c) => c.id === req.params.id);
  if (!inst) {
    res.status(404).json({ error: 'Checklist instance not found' });
    return;
  }

  const { itemId, remarks, reviewAction } = req.body as {
    itemId?: string;
    remarks?: string;
    reviewAction?: 'approve' | 'reopen';
  };
  const now = new Date().toISOString();

  if (itemId) {
    const item = inst.items.find((i) => i.id === itemId);
    if (item) {
      item.completed = !item.completed;
      item.completedAt = item.completed ? now : null;
      if (remarks !== undefined) item.remarks = remarks;
    }
    const doneCount = inst.items.filter((i) => i.completed).length;
    if (doneCount === 0) {
      inst.status = 'Not Started';
    } else if (doneCount === inst.items.length) {
      inst.status = db.settings.rrDefaults.requireManagerReview ? 'Pending Review' : 'Completed';
      addAuditLog(user.id, 'Checklist Completed', 'checklist', inst.id, 'In Progress', inst.status);
    } else {
      inst.status = 'In Progress';
    }
  } else if (reviewAction && userHasPermission(user, 'rr:review')) {
    inst.status = reviewAction === 'approve' ? 'Completed' : 'In Progress';
    inst.reviewedById = user.id;
    inst.reviewedAt = now;
    addAuditLog(user.id, `Checklist ${reviewAction === 'approve' ? 'Approved' : 'Reopened'}`, 'checklist', inst.id, 'Pending Review', inst.status);
  }

  saveDb();
  res.json({ checklist: inst });
});

// ── MODULE 07: ATTENDANCE MANAGEMENT ─────────────────────────────────────────

app.get('/api/attendance', resolveSessionUser, (req: AuthedRequest, res: Response) => {
  const db = getDb();
  const user = req.currentUser!;
  const { date, month } = req.query as { date?: string; month?: string };

  let records = db.attendanceRecords;
  if (user.roleId === 'hod') {
    records = records.filter((r) => r.departmentId === user.departmentId || r.employeeId === user.id);
  } else if (user.roleId === 'employee') {
    records = records.filter((r) => r.employeeId === user.id);
  }

  if (date) {
    records = records.filter((r) => r.date === date);
  } else if (month) {
    records = records.filter((r) => r.date.startsWith(month));
  }

  res.json({ records });
});

app.post('/api/attendance/check-in', resolveSessionUser, (req: AuthedRequest, res: Response) => {
  const db = getDb();
  const user = req.currentUser!;
  const today = getTodayIST();
  const existing = db.attendanceRecords.find(
    (a) => a.employeeId === user.id && a.date === today,
  );
  if (existing && existing.checkInTime) {
    res.status(409).json({ error: 'Duplicate check-in prevented: already checked in today.' });
    return;
  }
  const now = new Date().toISOString();
  if (existing) {
    existing.checkInTime = now;
    existing.status = 'Present';
    saveDb();
    res.json({ record: existing });
    return;
  }
  const rec: AttendanceRecord = {
    id: `ATT-${user.id}-${today}`,
    employeeId: user.id,
    departmentId: user.departmentId,
    date: today,
    checkInTime: now,
    checkOutTime: null,
    workingMinutes: 0,
    status: 'Present',
    correctedById: null,
    correctionReason: null,
    leaveType: null,
  };
  db.attendanceRecords.unshift(rec);
  addAuditLog(user.id, 'Attendance Check-In', 'attendance', rec.id, null, now);
  saveDb();
  res.status(201).json({ record: rec });
});

app.post('/api/attendance/check-out', resolveSessionUser, (req: AuthedRequest, res: Response) => {
  const db = getDb();
  const user = req.currentUser!;
  const today = getTodayIST();
  const rec = db.attendanceRecords.find((a) => a.employeeId === user.id && a.date === today);
  if (!rec || !rec.checkInTime) {
    res.status(400).json({ error: 'Invalid check-out: no active check-in found for today.' });
    return;
  }
  if (rec.checkOutTime) {
    res.status(409).json({ error: 'Already checked out for today.' });
    return;
  }
  const now = new Date();
  const inTime = new Date(rec.checkInTime);
  const diffMins = Math.max(1, Math.round((now.getTime() - inTime.getTime()) / 60000));
  rec.checkOutTime = now.toISOString();
  rec.workingMinutes = diffMins;
  addAuditLog(user.id, 'Attendance Check-Out', 'attendance', rec.id, null, `${diffMins} mins worked`);
  saveDb();
  res.json({ record: rec });
});

app.post(
  '/api/attendance/correct',
  resolveSessionUser,
  requirePermission('attendance:manage'),
  (req: AuthedRequest, res: Response) => {
    const db = getDb();
    const user = req.currentUser!;
    const { employeeId, date, status, reason, leaveType } = req.body as {
      employeeId?: string;
      date?: string;
      status?: AttendanceRecord['status'];
      reason?: string;
      leaveType?: string;
    };
    if (!employeeId || !date || !status) {
      res.status(400).json({ error: 'Employee, date, and status are required' });
      return;
    }
    const targetEmp = db.employees.find((e) => e.id === employeeId);
    if (!targetEmp) {
      res.status(404).json({ error: 'Employee not found' });
      return;
    }
    if (user.roleId === 'hod' && targetEmp.departmentId !== user.departmentId) {
      res.status(403).json({ error: 'Managers can only correct attendance for their own department.' });
      return;
    }

    let rec = db.attendanceRecords.find((a) => a.employeeId === employeeId && a.date === date);
    const prevStatus = rec?.status || 'None';
    if (!rec) {
      rec = {
        id: `ATT-${employeeId}-${date}`,
        employeeId,
        departmentId: targetEmp.departmentId,
        date,
        checkInTime: status === 'Present' || status === 'Half Day' ? `${date}T04:00:00Z` : null,
        checkOutTime: status === 'Present' ? `${date}T13:00:00Z` : status === 'Half Day' ? `${date}T08:30:00Z` : null,
        workingMinutes: status === 'Present' ? 540 : status === 'Half Day' ? 270 : 0,
        status,
        correctedById: user.id,
        correctionReason: reason || 'Authorized manager update',
        leaveType: leaveType || null,
      };
      db.attendanceRecords.unshift(rec);
    } else {
      rec.status = status;
      rec.correctedById = user.id;
      rec.correctionReason = reason || 'Authorized manager update';
      rec.leaveType = leaveType || null;
    }

    addNotification(
      employeeId,
      'Attendance Record Updated',
      `Your attendance on ${date} was marked ${status} by ${user.fullName}.`,
      'Attendance',
      'attendance',
      rec.id,
    );
    addAuditLog(user.id, 'Attendance Corrected', 'attendance', rec.id, prevStatus, `${status} (${reason || 'Manual update'})`);
    saveDb();
    res.json({ record: rec });
  },
);

// ── MODULE 08: NOTIFICATIONS ─────────────────────────────────────────────────

app.get('/api/notifications', resolveSessionUser, (req: AuthedRequest, res: Response) => {
  const db = getDb();
  const user = req.currentUser!;
  const list = db.notifications.filter((n) => n.recipientId === user.id);
  res.json({ notifications: list });
});

app.patch('/api/notifications/:id/read', resolveSessionUser, (req: AuthedRequest, res: Response) => {
  const db = getDb();
  const user = req.currentUser!;
  const item = db.notifications.find((n) => n.id === req.params.id && n.recipientId === user.id);
  if (!item) {
    res.status(404).json({ error: 'Notification not found' });
    return;
  }
  item.isRead = true;
  saveDb();
  res.json({ notification: item });
});

app.post('/api/notifications/read-all', resolveSessionUser, (req: AuthedRequest, res: Response) => {
  const db = getDb();
  const user = req.currentUser!;
  for (const n of db.notifications) {
    if (n.recipientId === user.id) n.isRead = true;
  }
  saveDb();
  res.json({ ok: true });
});

// ── MODULE 09: REPORTS & CSV EXPORT ──────────────────────────────────────────

app.get(
  '/api/reports/export',
  resolveSessionUser,
  requirePermission('reports:export'),
  (req: AuthedRequest, res: Response) => {
    const db = getDb();
    const user = req.currentUser!;
    const type = (req.query.type as string) || 'tasks';
    const today = getTodayIST();

    let csv = '';
    if (type === 'tasks') {
      const visible = db.tasks.filter((t) => canUserViewTask(user, t));
      csv = 'Task ID,Title,Department,Assigned To,Priority,Due Date,Status,Visibility,Overdue\n';
      for (const t of visible) {
        const dept = db.departments.find((d) => d.id === t.departmentId)?.name || '';
        const emp = db.employees.find((e) => e.id === t.assignedToId)?.fullName || '';
        const overdue = isTaskOverdue(t, today) ? 'Yes' : 'No';
        csv += `"${t.id}","${t.title.replace(/"/g, '""')}","${dept}","${emp}","${t.priority}","${t.dueDate}","${t.status}","${t.visibility}","${overdue}"\n`;
      }
    } else if (type === 'rr') {
      const checks =
        user.roleId === 'hod'
          ? db.checklistInstances.filter((c) => c.departmentId === user.departmentId)
          : db.checklistInstances;
      csv = 'Checklist ID,Responsibility,Department,Assignee,Frequency,Period,Status,Completed Items,Total Items\n';
      for (const c of checks) {
        const dept = db.departments.find((d) => d.id === c.departmentId)?.name || '';
        const emp = db.employees.find((e) => e.id === c.assignedEmployeeId)?.fullName || '';
        const done = c.items.filter((i) => i.completed).length;
        csv += `"${c.id}","${c.title.replace(/"/g, '""')}","${dept}","${emp}","${c.frequency}","${c.periodKey}","${c.status}",${done},${c.items.length}\n`;
      }
    } else {
      const att =
        user.roleId === 'hod'
          ? db.attendanceRecords.filter((a) => a.departmentId === user.departmentId)
          : db.attendanceRecords;
      csv = 'Record ID,Employee,Department,Date,Status,Check In,Check Out,Working Minutes\n';
      for (const a of att) {
        const dept = db.departments.find((d) => d.id === a.departmentId)?.name || 'Executive';
        const emp = db.employees.find((e) => e.id === a.employeeId)?.fullName || a.employeeId;
        csv += `"${a.id}","${emp}","${dept}","${a.date}","${a.status}","${a.checkInTime || ''}","${a.checkOutTime || ''}",${a.workingMinutes}\n`;
      }
    }

    addAuditLog(user.id, 'Report Exported', 'report', type, null, `CSV export (${type})`);
    res.setHeader('Content-Type', 'text/csv; charset=utf-8');
    res.setHeader('Content-Disposition', `attachment; filename="vestaone_${type}_${today}.csv"`);
    res.send(csv);
  },
);

// ── MODULE 10 & 11: SETTINGS & AUDIT LOGS ────────────────────────────────────

app.get('/api/settings', resolveSessionUser, (_req: AuthedRequest, res: Response) => {
  const db = getDb();
  res.json({ settings: db.settings });
});

app.patch(
  '/api/settings',
  resolveSessionUser,
  requirePermission('settings:manage'),
  (req: AuthedRequest, res: Response) => {
    const db = getDb();
    const updates = req.body as Partial<typeof db.settings>;

    // Enforce MD-only authority for Organization Secret Code
    if (
      updates.orgSecretCode !== undefined &&
      updates.orgSecretCode.trim().toUpperCase() !== (db.settings.orgSecretCode || '').toUpperCase()
    ) {
      if (req.currentUser?.roleId !== 'md') {
        res.status(403).json({
          error:
            'Permission denied: Only the Managing Director (MD) is authorized to modify the Organization Secret Code.',
        });
        return;
      }
      const prevCode = db.settings.orgSecretCode;
      const newCode = updates.orgSecretCode.trim().toUpperCase();
      db.settings.orgSecretCode = newCode;
      addAuditLog(
        req.currentUser!.id,
        'Org Secret Code Updated',
        'settings',
        'orgSecretCode',
        prevCode,
        newCode,
      );
    }

    db.settings = {
      ...db.settings,
      ...updates,
      orgSecretCode: db.settings.orgSecretCode,
      taskDefaults: { ...db.settings.taskDefaults, ...(updates.taskDefaults || {}) },
      rrDefaults: { ...db.settings.rrDefaults, ...(updates.rrDefaults || {}) },
      attendanceDefaults: { ...db.settings.attendanceDefaults, ...(updates.attendanceDefaults || {}) },
    };
    addAuditLog(req.currentUser!.id, 'Settings Updated', 'settings', 'organization_settings', null, 'Updated application configuration');
    saveDb();
    res.json({ settings: db.settings });
  },
);

app.get(
  '/api/audit-logs',
  resolveSessionUser,
  requirePermission('audit:view'),
  (_req: AuthedRequest, res: Response) => {
    const db = getDb();
    res.json({ auditLogs: db.auditLogs });
  },
);

// ── VITE / STATIC SERVING ────────────────────────────────────────────────────

async function startServer() {
  const PORT = 3000;
  if (process.env.NODE_ENV !== 'production') {
    const vite = await createViteServer({
      server: { middlewareMode: true },
      appType: 'spa',
    });
    app.use(vite.middlewares);
  } else {
    const distPath = path.resolve(process.cwd(), 'dist');
    if (fs.existsSync(distPath)) {
      app.use(express.static(distPath));
      app.get('*', (_req, res) => {
        res.sendFile(path.join(distPath, 'index.html'));
      });
    }
  }

  app.listen(PORT, '0.0.0.0', () => {
    console.log(`VestaOne server running on http://localhost:${PORT}`);
  });
}

startServer();
