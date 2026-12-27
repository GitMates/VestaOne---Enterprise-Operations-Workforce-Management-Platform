import fs from 'fs';
import path from 'path';
import type {
  AttendanceRecord,
  AuditLog,
  ChecklistInstance,
  Department,
  Employee,
  NotificationItem,
  OrganizationSettings,
  PermissionKey,
  RoleCode,
  RoleDefinition,
  RRTemplate,
  Responsibility,
  TaskItem,
} from '../src/types/vesta.ts';

export interface VestaDatabase {
  roles: RoleDefinition[];
  departments: Department[];
  employees: Employee[];
  tasks: TaskItem[];
  rrTemplates: RRTemplate[];
  responsibilities: Responsibility[];
  checklistInstances: ChecklistInstance[];
  attendanceRecords: AttendanceRecord[];
  notifications: NotificationItem[];
  auditLogs: AuditLog[];
  settings: OrganizationSettings;
  counters: {
    employeeSeq: number;
    taskSeq: number;
    rrSeq: number;
    checklistSeq: number;
    auditSeq: number;
    notifSeq: number;
  };
}

export function getTodayIST(): string {
  const now = new Date();
  const istOffset = 330 * 60 * 1000;
  const ist = new Date(now.getTime() + istOffset);
  return ist.toISOString().slice(0, 10);
}

export function getCurrentWeekKey(dateStr: string): string {
  const d = new Date(`${dateStr}T00:00:00Z`);
  const dayNum = d.getUTCDay() || 7;
  d.setUTCDate(d.getUTCDate() + 4 - dayNum);
  const yearStart = new Date(Date.UTC(d.getUTCFullYear(), 0, 1));
  const weekNo = Math.ceil(((d.getTime() - yearStart.getTime()) / 86400000 + 1) / 7);
  return `${d.getUTCFullYear()}-W${String(weekNo).padStart(2, '0')}`;
}

export function getPeriodKey(frequency: string, dateStr: string): string {
  if (frequency === 'Daily') return dateStr;
  if (frequency === 'Weekly') return getCurrentWeekKey(dateStr);
  if (frequency === 'Monthly') return dateStr.slice(0, 7);
  if (frequency === 'Quarterly') {
    const month = parseInt(dateStr.slice(5, 7), 10);
    const q = Math.ceil(month / 3);
    return `${dateStr.slice(0, 4)}-Q${q}`;
  }
  return dateStr;
}

function addDays(dateStr: string, days: number): string {
  const d = new Date(`${dateStr}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
}

function createInitialSeed(): VestaDatabase {
  const today = getTodayIST();
  const yesterday = addDays(today, -1);
  const twoDaysAgo = addDays(today, -2);
  const tomorrow = addDays(today, 1);
  const nextWeek = addDays(today, 5);
  const weekAgo = addDays(today, -7);
  const nowIso = new Date().toISOString();

  const roles: RoleDefinition[] = [
    {
      id: 'md',
      name: 'Managing Director',
      description: 'Executive governance across all departments, private MD directives, settings, and audit logs.',
      isSystem: true,
      permissions: [
        'dashboard:view',
        'departments:view',
        'departments:manage',
        'employees:view',
        'employees:manage',
        'roles:manage',
        'tasks:view_all',
        'tasks:create',
        'tasks:assign',
        'tasks:update',
        'tasks:review',
        'tasks:delete',
        'rr:manage',
        'rr:complete',
        'rr:review',
        'rr:monitor',
        'attendance:self',
        'attendance:manage',
        'reports:view',
        'reports:export',
        'settings:manage',
        'audit:view',
      ],
    },
    {
      id: 'gm',
      name: 'General Manager',
      description: 'Central operational leadership across all six departments, HOD oversight, and reporting.',
      isSystem: true,
      permissions: [
        'dashboard:view',
        'departments:view',
        'departments:manage',
        'employees:view',
        'employees:manage',
        'tasks:view_all',
        'tasks:create',
        'tasks:assign',
        'tasks:update',
        'tasks:review',
        'rr:manage',
        'rr:review',
        'rr:monitor',
        'attendance:self',
        'attendance:manage',
        'reports:view',
        'reports:export',
      ],
    },
    {
      id: 'hod',
      name: 'Department Manager / HOD',
      description: 'Department head responsible for team tasks, departmental R&R checklists, and team attendance.',
      isSystem: true,
      permissions: [
        'dashboard:view',
        'departments:view',
        'employees:view',
        'tasks:create',
        'tasks:assign',
        'tasks:update',
        'tasks:review',
        'rr:manage',
        'rr:complete',
        'rr:review',
        'rr:monitor',
        'attendance:self',
        'attendance:manage',
        'reports:view',
        'reports:export',
      ],
    },
    {
      id: 'employee',
      name: 'Employee',
      description: 'Individual contributor executing assigned tasks, recurring checklists, and daily attendance.',
      isSystem: true,
      permissions: [
        'dashboard:view',
        'tasks:update',
        'rr:complete',
        'attendance:self',
      ],
    },
  ];

  const departments: Department[] = [
    {
      id: 'dept-hr',
      code: 'HR',
      name: 'HR & Admin',
      headEmployeeId: 'VST-003',
      description: 'Human resources, attendance governance, recruitment, statutory compliance, and Coimbatore office administration.',
      active: true,
      createdAt: '2024-01-10T09:00:00Z',
      updatedAt: nowIso,
    },
    {
      id: 'dept-fin',
      code: 'FIN',
      name: 'Finance & Accounts',
      headEmployeeId: 'VST-004',
      description: 'Project budgeting, vendor disbursements, GST & RERA escrow reconciliation, and financial reporting.',
      active: true,
      createdAt: '2024-01-10T09:00:00Z',
      updatedAt: nowIso,
    },
    {
      id: 'dept-tech',
      code: 'TECH',
      name: 'Technical',
      headEmployeeId: 'VST-005',
      description: 'Structural engineering review, MEP specifications, quality audits, and CAD/BIM documentation.',
      active: true,
      createdAt: '2024-01-10T09:00:00Z',
      updatedAt: nowIso,
    },
    {
      id: 'dept-proj',
      code: 'PROJ',
      name: 'Project Development',
      headEmployeeId: 'VST-006',
      description: 'On-site execution across Coimbatore residential & commercial developments, contractor tracking, and material planning.',
      active: true,
      createdAt: '2024-01-10T09:00:00Z',
      updatedAt: nowIso,
    },
    {
      id: 'dept-crm',
      code: 'CRM',
      name: 'CRM',
      headEmployeeId: 'VST-007',
      description: 'Customer bookings, milestone demand notes, handover coordination, and post-sales support.',
      active: true,
      createdAt: '2024-01-10T09:00:00Z',
      updatedAt: nowIso,
    },
    {
      id: 'dept-mkt',
      code: 'MKT',
      name: 'Marketing & Channel Partner',
      headEmployeeId: 'VST-008',
      description: 'Brand campaigns, digital lead generation, site walk-ins, and Coimbatore channel partner network.',
      active: true,
      createdAt: '2024-01-10T09:00:00Z',
      updatedAt: nowIso,
    },
  ];

  const employees: Employee[] = [
    {
      id: 'VST-001',
      fullName: 'Vikramaditya Sundaram',
      email: 'md@vesta.in',
      username: 'md',
      mobile: '+91 98422 10001',
      departmentId: null,
      designation: 'Managing Director',
      reportingManagerId: null,
      roleId: 'md',
      joiningDate: '2018-04-01',
      status: 'Active',
      password: 'vesta123',
    },
    {
      id: 'VST-002',
      fullName: 'Aravindh Natarajan',
      email: 'gm@vesta.in',
      username: 'gm',
      mobile: '+91 98422 10002',
      departmentId: null,
      designation: 'General Manager',
      reportingManagerId: 'VST-001',
      roleId: 'gm',
      joiningDate: '2019-06-15',
      status: 'Active',
      password: 'vesta123',
    },
    {
      id: 'VST-003',
      fullName: 'Meenakshi Ramanathan',
      email: 'hr.hod@vesta.in',
      username: 'hr.hod',
      mobile: '+91 98422 10003',
      departmentId: 'dept-hr',
      designation: 'Manager / HOD - HR & Admin',
      reportingManagerId: 'VST-002',
      roleId: 'hod',
      joiningDate: '2020-02-10',
      status: 'Active',
      password: 'vesta123',
    },
    {
      id: 'VST-004',
      fullName: 'Karthikeyan Subramanian',
      email: 'finance.hod@vesta.in',
      username: 'finance.hod',
      mobile: '+91 98422 10004',
      departmentId: 'dept-fin',
      designation: 'Manager / HOD - Finance & Accounts',
      reportingManagerId: 'VST-002',
      roleId: 'hod',
      joiningDate: '2020-08-01',
      status: 'Active',
      password: 'vesta123',
    },
    {
      id: 'VST-005',
      fullName: 'Senthil Kumar Velusamy',
      email: 'tech.hod@vesta.in',
      username: 'tech.hod',
      mobile: '+91 98422 10005',
      departmentId: 'dept-tech',
      designation: 'Manager / HOD - Technical',
      reportingManagerId: 'VST-002',
      roleId: 'hod',
      joiningDate: '2021-01-18',
      status: 'Active',
      password: 'vesta123',
    },
    {
      id: 'VST-006',
      fullName: 'Prakash Rajendran',
      email: 'project.hod@vesta.in',
      username: 'project.hod',
      mobile: '+91 98422 10006',
      departmentId: 'dept-proj',
      designation: 'Manager / HOD - Project Development',
      reportingManagerId: 'VST-002',
      roleId: 'hod',
      joiningDate: '2019-11-04',
      status: 'Active',
      password: 'vesta123',
    },
    {
      id: 'VST-007',
      fullName: 'Divya Bharathi Krishnamoorthy',
      email: 'crm.hod@vesta.in',
      username: 'crm.hod',
      mobile: '+91 98422 10007',
      departmentId: 'dept-crm',
      designation: 'Manager / HOD - CRM',
      reportingManagerId: 'VST-002',
      roleId: 'hod',
      joiningDate: '2021-07-12',
      status: 'Active',
      password: 'vesta123',
    },
    {
      id: 'VST-008',
      fullName: 'Harishankar Balaji',
      email: 'marketing.hod@vesta.in',
      username: 'marketing.hod',
      mobile: '+91 98422 10008',
      departmentId: 'dept-mkt',
      designation: 'Manager / HOD - Marketing & Channel Partner',
      reportingManagerId: 'VST-002',
      roleId: 'hod',
      joiningDate: '2022-03-01',
      status: 'Active',
      password: 'vesta123',
    },
    {
      id: 'VST-009',
      fullName: 'Nandhini Balasubramanian',
      email: 'nandhini@vesta.in',
      username: 'nandhini',
      mobile: '+91 98422 10009',
      departmentId: 'dept-hr',
      designation: 'HR Executive',
      reportingManagerId: 'VST-003',
      roleId: 'employee',
      joiningDate: '2023-05-15',
      status: 'Active',
      password: 'vesta123',
    },
    {
      id: 'VST-010',
      fullName: 'Gowtham Venkatesh',
      email: 'gowtham@vesta.in',
      username: 'gowtham',
      mobile: '+91 98422 10010',
      departmentId: 'dept-fin',
      designation: 'Senior Accounts Executive',
      reportingManagerId: 'VST-004',
      roleId: 'employee',
      joiningDate: '2022-09-20',
      status: 'Active',
      password: 'vesta123',
    },
    {
      id: 'VST-011',
      fullName: 'Deepak Selvaraj',
      email: 'deepak@vesta.in',
      username: 'deepak',
      mobile: '+91 98422 10011',
      departmentId: 'dept-tech',
      designation: 'Structural QA Engineer',
      reportingManagerId: 'VST-005',
      roleId: 'employee',
      joiningDate: '2023-01-09',
      status: 'Active',
      password: 'vesta123',
    },
    {
      id: 'VST-012',
      fullName: 'Saravanan Muthusamy',
      email: 'saravanan@vesta.in',
      username: 'saravanan',
      mobile: '+91 98422 10012',
      departmentId: 'dept-proj',
      designation: 'Site Engineer',
      reportingManagerId: 'VST-006',
      roleId: 'employee',
      joiningDate: '2022-04-11',
      status: 'Active',
      password: 'vesta123',
    },
    {
      id: 'VST-013',
      fullName: 'Kavitha Palanisamy',
      email: 'kavitha@vesta.in',
      username: 'kavitha',
      mobile: '+91 98422 10013',
      departmentId: 'dept-crm',
      designation: 'Customer Relations Specialist',
      reportingManagerId: 'VST-007',
      roleId: 'employee',
      joiningDate: '2023-08-01',
      status: 'Active',
      password: 'vesta123',
    },
    {
      id: 'VST-014',
      fullName: 'Raghavendra Prasad',
      email: 'raghav@vesta.in',
      username: 'raghav',
      mobile: '+91 98422 10014',
      departmentId: 'dept-mkt',
      designation: 'Channel Partner Coordinator',
      reportingManagerId: 'VST-008',
      roleId: 'employee',
      joiningDate: '2024-02-19',
      status: 'Active',
      password: 'vesta123',
    },
  ];

  const tasks: TaskItem[] = [
    {
      id: 'TSK-1001',
      title: 'Saravanampatti Land Parcel Board Valuation & Confidential Term Sheet',
      description:
        'Prepare confidential acquisition dossier, legal title diligence summary, and cashflow IRR projection for the 4.2-acre Saravanampatti parcel.',
      departmentId: 'dept-fin',
      relatedDepartmentId: 'dept-proj',
      assignedById: 'VST-001',
      assignedToId: 'VST-001',
      reviewerId: null,
      priority: 'Critical',
      startDate: weekAgo,
      dueDate: tomorrow,
      status: 'In Progress',
      visibility: 'MD-private',
      projectReference: 'Vesta Land Bank Q4',
      parentTaskId: null,
      recurrence: 'One-time',
      remarks: 'Strict board-level confidentiality enforced.',
      checklist: [
        { id: 'c1', label: 'Review legal encumbrance certificate', completed: true, completedAt: yesterday },
        { id: 'c2', label: 'Validate land valuation benchmark', completed: true, completedAt: yesterday },
        { id: 'c3', label: 'Finalize promoter term sheet draft', completed: false, completedAt: null },
      ],
      attachments: [
        { id: 'a1', name: 'Saravanampatti_Valuation_Brief.pdf', size: '2.4 MB', uploadedBy: 'VST-001', uploadedAt: yesterday },
      ],
      comments: [
        { id: 'cm1', authorId: 'VST-001', text: 'Need final stamp duty sensitivity before Friday board call.', createdAt: yesterday },
      ],
      activityLogs: [
        { id: 'al1', userId: 'VST-001', action: 'Task created', detail: 'Created with MD-private visibility', timestamp: weekAgo },
        { id: 'al2', userId: 'VST-001', action: 'Checklist updated', detail: 'Completed 2 of 3 items', timestamp: yesterday },
      ],
      createdAt: weekAgo,
      updatedAt: yesterday,
      completedAt: null,
    },
    {
      id: 'TSK-1002',
      title: 'Executive Succession & Annual Compensation Framework',
      description: 'Confidential MD review of FY27 leadership compensation bands and retention incentives.',
      departmentId: 'dept-hr',
      relatedDepartmentId: null,
      assignedById: 'VST-001',
      assignedToId: 'VST-001',
      reviewerId: null,
      priority: 'High',
      startDate: twoDaysAgo,
      dueDate: nextWeek,
      status: 'Acknowledged',
      visibility: 'MD-private',
      projectReference: 'FY27 Governance',
      parentTaskId: null,
      recurrence: 'One-time',
      remarks: 'Private MD review item.',
      checklist: [
        { id: 'c4', label: 'Audit FY26 HOD KPI scorecards', completed: true, completedAt: yesterday },
        { id: 'c5', label: 'Sign off bonus pool cap', completed: false, completedAt: null },
      ],
      attachments: [],
      comments: [],
      activityLogs: [
        { id: 'al3', userId: 'VST-001', action: 'Task created', detail: 'Created with MD-private visibility', timestamp: twoDaysAgo },
      ],
      createdAt: twoDaysAgo,
      updatedAt: yesterday,
      completedAt: null,
    },
    {
      id: 'TSK-1003',
      title: 'Complete Site Inspection — Prakriti Tower B Pouring',
      description: 'Conduct full structural and shuttering inspection at Prakriti Residence Tower B prior to 6th slab concrete pour.',
      departmentId: 'dept-proj',
      relatedDepartmentId: 'dept-tech',
      assignedById: 'VST-002',
      assignedToId: 'VST-012',
      reviewerId: 'VST-006',
      priority: 'Critical',
      startDate: twoDaysAgo,
      dueDate: today,
      status: 'In Progress',
      visibility: 'Organization-wide',
      projectReference: 'Vesta Prakriti Phase II',
      parentTaskId: null,
      recurrence: 'One-time',
      remarks: 'Coordinate closely with Structural QA before RMC batch arrives.',
      checklist: [
        { id: 'c6', label: 'Visit construction site.', completed: true, completedAt: yesterday },
        { id: 'c7', label: 'Inspect the building progress.', completed: true, completedAt: yesterday },
        { id: 'c8', label: 'Capture site photographs.', completed: true, completedAt: today },
        { id: 'c9', label: 'Prepare inspection report.', completed: false, completedAt: null },
        { id: 'c10', label: 'Submit report to manager.', completed: false, completedAt: null },
      ],
      attachments: [
        { id: 'a2', name: 'TowerB_Rebar_Inspection_Photos.zip', size: '8.1 MB', uploadedBy: 'VST-012', uploadedAt: today },
      ],
      comments: [
        { id: 'cm2', authorId: 'VST-006', text: 'Ensure cube test register numbers are attached to the final PDF.', createdAt: yesterday },
      ],
      activityLogs: [
        { id: 'al4', userId: 'VST-002', action: 'Task assigned', detail: 'Assigned to Saravanan Muthusamy', timestamp: twoDaysAgo },
        { id: 'al5', userId: 'VST-012', action: 'Status updated', detail: 'Moved to In Progress', timestamp: yesterday },
      ],
      createdAt: twoDaysAgo,
      updatedAt: today,
      completedAt: null,
    },
    {
      id: 'TSK-1004',
      title: 'Q3 RERA Escrow & Contractor Milestone Audit',
      description: 'Reconcile Phase II contractor running bills against RERA 70% escrow withdrawal certificates.',
      departmentId: 'dept-fin',
      relatedDepartmentId: 'dept-proj',
      assignedById: 'VST-002',
      assignedToId: 'VST-004',
      reviewerId: 'VST-002',
      priority: 'High',
      startDate: weekAgo,
      dueDate: yesterday,
      status: 'In Progress',
      visibility: 'Department-only',
      projectReference: 'RERA Compliance 2026',
      parentTaskId: null,
      recurrence: 'Quarterly',
      remarks: 'Delayed awaiting revised civil BOQ certification.',
      checklist: [
        { id: 'c11', label: 'Match bank escrow statements', completed: true, completedAt: twoDaysAgo },
        { id: 'c12', label: 'Verify CA Form-3 certificate', completed: false, completedAt: null },
      ],
      attachments: [],
      comments: [
        { id: 'cm3', authorId: 'VST-004', text: 'Pending engineer quantity sign-off from Project Development.', createdAt: yesterday },
      ],
      activityLogs: [
        { id: 'al6', userId: 'VST-002', action: 'Task assigned', detail: 'Assigned to Karthikeyan Subramanian', timestamp: weekAgo },
      ],
      createdAt: weekAgo,
      updatedAt: yesterday,
      completedAt: null,
    },
    {
      id: 'TSK-1005',
      title: 'Structural MEP Clash Resolution — Race Course Commercial',
      description: 'Resolve HVAC ducting clash on Level 3 parking beam soffits and issue revised GFC drawings.',
      departmentId: 'dept-tech',
      relatedDepartmentId: 'dept-proj',
      assignedById: 'VST-002',
      assignedToId: 'VST-005',
      reviewerId: 'VST-002',
      priority: 'High',
      startDate: twoDaysAgo,
      dueDate: tomorrow,
      status: 'Pending Review',
      visibility: 'Organization-wide',
      projectReference: 'Vesta Race Course Plaza',
      parentTaskId: null,
      recurrence: 'One-time',
      remarks: 'Revised GFC sheets uploaded for GM sign-off.',
      checklist: [
        { id: 'c13', label: 'Review BIM clash report', completed: true, completedAt: twoDaysAgo },
        { id: 'c14', label: 'Issue GFC Rev-04 structural sheet', completed: true, completedAt: yesterday },
      ],
      attachments: [
        { id: 'a3', name: 'GFC_Rev04_MEP_Clearance.dwg', size: '4.7 MB', uploadedBy: 'VST-005', uploadedAt: yesterday },
      ],
      comments: [],
      activityLogs: [
        { id: 'al7', userId: 'VST-005', action: 'Sent for review', detail: 'Submitted to Aravindh Natarajan (GM)', timestamp: yesterday },
      ],
      createdAt: twoDaysAgo,
      updatedAt: yesterday,
      completedAt: null,
    },
    {
      id: 'TSK-1006',
      title: 'Coimbatore Channel Partner Summit Invitations & Kit',
      description: 'Finalize partner tier list, brochure print run, and RSVP tracking for November broker briefing.',
      departmentId: 'dept-mkt',
      relatedDepartmentId: 'dept-crm',
      assignedById: 'VST-008',
      assignedToId: 'VST-014',
      reviewerId: 'VST-008',
      priority: 'Medium',
      startDate: weekAgo,
      dueDate: twoDaysAgo,
      status: 'Completed',
      visibility: 'Organization-wide',
      projectReference: 'Prakriti Launch Campaign',
      parentTaskId: null,
      recurrence: 'One-time',
      remarks: 'All 48 registered channel partners confirmed.',
      checklist: [
        { id: 'c15', label: 'Verify partner RERA numbers', completed: true, completedAt: twoDaysAgo },
        { id: 'c16', label: 'Dispatch invitation kits', completed: true, completedAt: twoDaysAgo },
      ],
      attachments: [],
      comments: [],
      activityLogs: [
        { id: 'al8', userId: 'VST-014', action: 'Task completed', detail: 'All kits dispatched across Coimbatore South & East', timestamp: twoDaysAgo },
      ],
      createdAt: weekAgo,
      updatedAt: twoDaysAgo,
      completedAt: `${twoDaysAgo}T16:30:00Z`,
    },
    {
      id: 'TSK-1007',
      title: 'Tower A Handover Snag Closure & Possession Letters',
      description: 'Verify plumbing & electrical snag closures for 18 apartments and dispatch final demand-cum-possession letters.',
      departmentId: 'dept-crm',
      relatedDepartmentId: 'dept-tech',
      assignedById: 'VST-007',
      assignedToId: 'VST-013',
      reviewerId: 'VST-007',
      priority: 'High',
      startDate: twoDaysAgo,
      dueDate: nextWeek,
      status: 'Assigned',
      visibility: 'Organization-wide',
      projectReference: 'Vesta Prakriti Phase I',
      parentTaskId: null,
      recurrence: 'One-time',
      remarks: 'Priority for NRI buyers arriving next week.',
      checklist: [
        { id: 'c17', label: 'Confirm snag sign-off sheet', completed: false, completedAt: null },
        { id: 'c18', label: 'Generate GST final ledger', completed: false, completedAt: null },
      ],
      attachments: [],
      comments: [],
      activityLogs: [
        { id: 'al9', userId: 'VST-007', action: 'Task created', detail: 'Assigned to Kavitha Palanisamy', timestamp: twoDaysAgo },
      ],
      createdAt: twoDaysAgo,
      updatedAt: twoDaysAgo,
      completedAt: null,
    },
    {
      id: 'TSK-1008',
      title: 'Site Safety Induction & PF Compliance Verification',
      description: 'Audit new site contractor worker onboarding documents and monthly EPFO challan filing.',
      departmentId: 'dept-hr',
      relatedDepartmentId: 'dept-proj',
      assignedById: 'VST-003',
      assignedToId: 'VST-009',
      reviewerId: 'VST-003',
      priority: 'Medium',
      startDate: weekAgo,
      dueDate: yesterday,
      status: 'Reopened',
      visibility: 'Department-only',
      projectReference: 'Statutory Audit Nov',
      parentTaskId: null,
      recurrence: 'Monthly',
      remarks: 'Reopened to include 6 newly mobilized electrical technicians.',
      checklist: [
        { id: 'c19', label: 'Collect Aadhaar & safety cards', completed: true, completedAt: twoDaysAgo },
        { id: 'c20', label: 'Update contractor muster roll', completed: false, completedAt: null },
      ],
      attachments: [],
      comments: [],
      activityLogs: [
        { id: 'al10', userId: 'VST-003', action: 'Task reopened', detail: '6 additional technicians mobilized at site', timestamp: yesterday },
      ],
      createdAt: weekAgo,
      updatedAt: yesterday,
      completedAt: null,
    },
  ];

  const rrTemplates: RRTemplate[] = [
    {
      id: 'TPL-HR-01',
      title: 'Attendance & Leave Governance',
      description: 'Daily monitoring of workforce check-ins, absence alerts, and leave records.',
      departmentId: 'dept-hr',
      frequency: 'Daily',
      checklistItems: [
        'Review daily biometric/portal check-in exceptions',
        'Verify approved leave records against muster',
        'Follow up on missing check-outs from prior day',
        'Update onboarding documentation status',
      ],
      active: true,
    },
    {
      id: 'TPL-FIN-01',
      title: 'Daily Cashflow & Payment Reconciliation',
      description: 'Track customer receipts, contractor payouts, and bank reconciliation.',
      departmentId: 'dept-fin',
      frequency: 'Daily',
      checklistItems: [
        'Reconcile RERA escrow inflows for the day',
        'Verify urgent vendor invoice approvals',
        'Update petty cash & site imprest register',
      ],
      active: true,
    },
    {
      id: 'TPL-TECH-01',
      title: 'Technical Issue & Drawing Control',
      description: 'Monitor RFI logs, structural quality observations, and drawing revisions.',
      departmentId: 'dept-tech',
      frequency: 'Weekly',
      checklistItems: [
        'Review open site RFIs and close pending queries',
        'Audit concrete cube & steel test lab reports',
        'Verify latest GFC drawing register at site office',
      ],
      active: true,
    },
    {
      id: 'TPL-PROJ-01',
      title: 'Site Progress & Material Verification',
      description: 'Daily construction progress monitoring, contractor headcount, and material stock check.',
      departmentId: 'dept-proj',
      frequency: 'Daily',
      checklistItems: [
        'Review construction progress.',
        'Check contractor updates.',
        'Verify material requirements.',
        'Submit daily progress report.',
      ],
      active: true,
    },
    {
      id: 'TPL-CRM-01',
      title: 'Customer Enquiry & Follow-up Desk',
      description: 'Monitor incoming buyer enquiries, payment reminders, and post-sale ticket resolution.',
      departmentId: 'dept-crm',
      frequency: 'Daily',
      checklistItems: [
        'Review new customer enquiries and assign callbacks',
        'Log follow-ups for scheduled milestone demand notes',
        'Update customer feedback tracker',
      ],
      active: true,
    },
    {
      id: 'TPL-MKT-01',
      title: 'Weekly Campaign & Channel Partner Report',
      description: 'Track digital CPL, site walk-in conversion, and channel partner briefings.',
      departmentId: 'dept-mkt',
      frequency: 'Weekly',
      checklistItems: [
        'Compile weekly qualified lead volume by source',
        'Audit channel partner walk-in registrations',
        'Review campaign ad spend vs site visit targets',
      ],
      active: true,
    },
  ];

  const responsibilities: Responsibility[] = [
    {
      id: 'RR-201',
      templateId: 'TPL-PROJ-01',
      title: 'Daily Site Progress & Contractor Review',
      description: 'Ensure daily slab/finishing progress, contractor workforce counts, and steel/cement stock levels are logged.',
      departmentId: 'dept-proj',
      assignedRoleId: 'hod',
      assignedEmployeeId: 'VST-006',
      reviewerId: 'VST-002',
      frequency: 'Daily',
      effectiveStartDate: weekAgo,
      endDate: null,
      checklistItems: [
        { id: 'ri1', label: 'Review construction progress.' },
        { id: 'ri2', label: 'Check contractor updates.' },
        { id: 'ri3', label: 'Verify material requirements.' },
        { id: 'ri4', label: 'Submit daily progress report.' },
      ],
      status: 'Active',
      createdAt: weekAgo,
    },
    {
      id: 'RR-202',
      templateId: 'TPL-PROJ-01',
      title: 'Site Engineer Daily Safety & Material Log',
      description: 'Verify site safety gear compliance, RMC delivery challans, and evening work log.',
      departmentId: 'dept-proj',
      assignedRoleId: 'employee',
      assignedEmployeeId: 'VST-012',
      reviewerId: 'VST-006',
      frequency: 'Daily',
      effectiveStartDate: weekAgo,
      endDate: null,
      checklistItems: [
        { id: 'ri5', label: 'Inspect PPE compliance at Tower B.' },
        { id: 'ri6', label: 'Log cement & steel stock receipt.' },
        { id: 'ri7', label: 'Capture evening progress photos.' },
      ],
      status: 'Active',
      createdAt: weekAgo,
    },
    {
      id: 'RR-203',
      templateId: 'TPL-HR-01',
      title: 'Daily Attendance & Leave Desk Monitoring',
      description: 'Track organization-wide attendance exceptions and leave applications.',
      departmentId: 'dept-hr',
      assignedRoleId: 'hod',
      assignedEmployeeId: 'VST-003',
      reviewerId: 'VST-002',
      frequency: 'Daily',
      effectiveStartDate: weekAgo,
      endDate: null,
      checklistItems: [
        { id: 'ri8', label: 'Audit today check-in log by 10:15 AM.' },
        { id: 'ri9', label: 'Process pending leave requests.' },
        { id: 'ri10', label: 'Verify site manpower attendance sheet.' },
      ],
      status: 'Active',
      createdAt: weekAgo,
    },
    {
      id: 'RR-204',
      templateId: 'TPL-FIN-01',
      title: 'Daily RERA Escrow & Vendor Cashflow Check',
      description: 'Reconcile daily buyer installments and vendor payment queue.',
      departmentId: 'dept-fin',
      assignedRoleId: 'hod',
      assignedEmployeeId: 'VST-004',
      reviewerId: 'VST-002',
      frequency: 'Daily',
      effectiveStartDate: weekAgo,
      endDate: null,
      checklistItems: [
        { id: 'ri11', label: 'Reconcile daily NEFT/RTGS customer receipts.' },
        { id: 'ri12', label: 'Validate contractor bill deduction entries.' },
        { id: 'ri13', label: 'Submit cash position summary.' },
      ],
      status: 'Active',
      createdAt: weekAgo,
    },
    {
      id: 'RR-205',
      templateId: 'TPL-TECH-01',
      title: 'Weekly Technical QA & Lab Compliance',
      description: 'Review structural quality lab reports and RFI backlog across active sites.',
      departmentId: 'dept-tech',
      assignedRoleId: 'hod',
      assignedEmployeeId: 'VST-005',
      reviewerId: 'VST-002',
      frequency: 'Weekly',
      effectiveStartDate: weekAgo,
      endDate: null,
      checklistItems: [
        { id: 'ri14', label: 'Verify 7-day & 28-day cube test registers.' },
        { id: 'ri15', label: 'Close outstanding MEP site RFIs.' },
        { id: 'ri16', label: 'Update GFC drawing distribution log.' },
      ],
      status: 'Active',
      createdAt: weekAgo,
    },
    {
      id: 'RR-206',
      templateId: 'TPL-CRM-01',
      title: 'Daily Customer Follow-up & Enquiry Desk',
      description: 'Ensure zero unacknowledged buyer queries and timely demand note calls.',
      departmentId: 'dept-crm',
      assignedRoleId: 'employee',
      assignedEmployeeId: 'VST-013',
      reviewerId: 'VST-007',
      frequency: 'Daily',
      effectiveStartDate: weekAgo,
      endDate: null,
      checklistItems: [
        { id: 'ri17', label: 'Acknowledge all new portal enquiries.' },
        { id: 'ri18', label: 'Follow up on overdue installment reminders.' },
        { id: 'ri19', label: 'Log post-visit buyer feedback notes.' },
      ],
      status: 'Active',
      createdAt: weekAgo,
    },
    {
      id: 'RR-207',
      templateId: 'TPL-MKT-01',
      title: 'Weekly Channel Partner & Lead Analytics',
      description: 'Compile lead funnel and broker walk-in metrics every week.',
      departmentId: 'dept-mkt',
      assignedRoleId: 'hod',
      assignedEmployeeId: 'VST-008',
      reviewerId: 'VST-002',
      frequency: 'Weekly',
      effectiveStartDate: weekAgo,
      endDate: null,
      checklistItems: [
        { id: 'ri20', label: 'Compile digital lead CPL & conversion rate.' },
        { id: 'ri21', label: 'Verify channel partner site visit tags.' },
        { id: 'ri22', label: 'Submit weekly marketing summary to GM.' },
      ],
      status: 'Active',
      createdAt: weekAgo,
    },
  ];

  const weekKey = getCurrentWeekKey(today);
  const checklistInstances: ChecklistInstance[] = [
    // Historical yesterday instance preserved!
    {
      id: 'CHK-501',
      responsibilityId: 'RR-201',
      title: 'Daily Site Progress & Contractor Review',
      departmentId: 'dept-proj',
      assignedEmployeeId: 'VST-006',
      frequency: 'Daily',
      periodKey: yesterday,
      dueDate: yesterday,
      status: 'Completed',
      items: [
        { id: 'ri1', label: 'Review construction progress.', completed: true, completedAt: `${yesterday}T17:10:00Z`, remarks: 'Tower B shuttering 95% complete.', attachmentName: null },
        { id: 'ri2', label: 'Check contractor updates.', completed: true, completedAt: `${yesterday}T17:12:00Z`, remarks: '42 masons + 18 bar benders active.', attachmentName: null },
        { id: 'ri3', label: 'Verify material requirements.', completed: true, completedAt: `${yesterday}T17:15:00Z`, remarks: '12T Fe550 steel scheduled.', attachmentName: null },
        { id: 'ri4', label: 'Submit daily progress report.', completed: true, completedAt: `${yesterday}T18:00:00Z`, remarks: 'Uploaded DPR #114.', attachmentName: 'DPR_114.pdf' },
      ],
      generatedAt: `${yesterday}T03:00:00Z`,
      reviewedById: 'VST-002',
      reviewedAt: `${yesterday}T19:00:00Z`,
    },
    {
      id: 'CHK-502',
      responsibilityId: 'RR-202',
      title: 'Site Engineer Daily Safety & Material Log',
      departmentId: 'dept-proj',
      assignedEmployeeId: 'VST-012',
      frequency: 'Daily',
      periodKey: yesterday,
      dueDate: yesterday,
      status: 'Missed',
      items: [
        { id: 'ri5', label: 'Inspect PPE compliance at Tower B.', completed: true, completedAt: `${yesterday}T11:00:00Z`, remarks: 'Checked.', attachmentName: null },
        { id: 'ri6', label: 'Log cement & steel stock receipt.', completed: false, completedAt: null, remarks: '', attachmentName: null },
        { id: 'ri7', label: 'Capture evening progress photos.', completed: false, completedAt: null, remarks: '', attachmentName: null },
      ],
      generatedAt: `${yesterday}T03:00:00Z`,
      reviewedById: null,
      reviewedAt: null,
    },
    // Today's active instances
    {
      id: 'CHK-503',
      responsibilityId: 'RR-201',
      title: 'Daily Site Progress & Contractor Review',
      departmentId: 'dept-proj',
      assignedEmployeeId: 'VST-006',
      frequency: 'Daily',
      periodKey: today,
      dueDate: today,
      status: 'In Progress',
      items: [
        { id: 'ri1', label: 'Review construction progress.', completed: true, completedAt: `${today}T06:30:00Z`, remarks: 'Morning walk completed.', attachmentName: null },
        { id: 'ri2', label: 'Check contractor updates.', completed: true, completedAt: `${today}T06:45:00Z`, remarks: 'Headcount verified.', attachmentName: null },
        { id: 'ri3', label: 'Verify material requirements.', completed: false, completedAt: null, remarks: '', attachmentName: null },
        { id: 'ri4', label: 'Submit daily progress report.', completed: false, completedAt: null, remarks: '', attachmentName: null },
      ],
      generatedAt: `${today}T03:00:00Z`,
      reviewedById: null,
      reviewedAt: null,
    },
    {
      id: 'CHK-504',
      responsibilityId: 'RR-202',
      title: 'Site Engineer Daily Safety & Material Log',
      departmentId: 'dept-proj',
      assignedEmployeeId: 'VST-012',
      frequency: 'Daily',
      periodKey: today,
      dueDate: today,
      status: 'In Progress',
      items: [
        { id: 'ri5', label: 'Inspect PPE compliance at Tower B.', completed: true, completedAt: `${today}T05:10:00Z`, remarks: 'All harnesses inspected.', attachmentName: null },
        { id: 'ri6', label: 'Log cement & steel stock receipt.', completed: false, completedAt: null, remarks: '', attachmentName: null },
        { id: 'ri7', label: 'Capture evening progress photos.', completed: false, completedAt: null, remarks: '', attachmentName: null },
      ],
      generatedAt: `${today}T03:00:00Z`,
      reviewedById: null,
      reviewedAt: null,
    },
    {
      id: 'CHK-505',
      responsibilityId: 'RR-203',
      title: 'Daily Attendance & Leave Desk Monitoring',
      departmentId: 'dept-hr',
      assignedEmployeeId: 'VST-003',
      frequency: 'Daily',
      periodKey: today,
      dueDate: today,
      status: 'Completed',
      items: [
        { id: 'ri8', label: 'Audit today check-in log by 10:15 AM.', completed: true, completedAt: `${today}T04:50:00Z`, remarks: 'All 14 staff accounted for.', attachmentName: null },
        { id: 'ri9', label: 'Process pending leave requests.', completed: true, completedAt: `${today}T05:15:00Z`, remarks: 'Approved 1 casual leave.', attachmentName: null },
        { id: 'ri10', label: 'Verify site manpower attendance sheet.', completed: true, completedAt: `${today}T05:30:00Z`, remarks: 'Synced with Project HOD.', attachmentName: null },
      ],
      generatedAt: `${today}T03:00:00Z`,
      reviewedById: null,
      reviewedAt: null,
    },
    {
      id: 'CHK-506',
      responsibilityId: 'RR-204',
      title: 'Daily RERA Escrow & Vendor Cashflow Check',
      departmentId: 'dept-fin',
      assignedEmployeeId: 'VST-004',
      frequency: 'Daily',
      periodKey: today,
      dueDate: today,
      status: 'Not Started',
      items: [
        { id: 'ri11', label: 'Reconcile daily NEFT/RTGS customer receipts.', completed: false, completedAt: null, remarks: '', attachmentName: null },
        { id: 'ri12', label: 'Validate contractor bill deduction entries.', completed: false, completedAt: null, remarks: '', attachmentName: null },
        { id: 'ri13', label: 'Submit cash position summary.', completed: false, completedAt: null, remarks: '', attachmentName: null },
      ],
      generatedAt: `${today}T03:00:00Z`,
      reviewedById: null,
      reviewedAt: null,
    },
    {
      id: 'CHK-507',
      responsibilityId: 'RR-205',
      title: 'Weekly Technical QA & Lab Compliance',
      departmentId: 'dept-tech',
      assignedEmployeeId: 'VST-005',
      frequency: 'Weekly',
      periodKey: weekKey,
      dueDate: nextWeek,
      status: 'In Progress',
      items: [
        { id: 'ri14', label: 'Verify 7-day & 28-day cube test registers.', completed: true, completedAt: yesterday, remarks: 'M30 strength achieved.', attachmentName: null },
        { id: 'ri15', label: 'Close outstanding MEP site RFIs.', completed: false, completedAt: null, remarks: '', attachmentName: null },
        { id: 'ri16', label: 'Update GFC drawing distribution log.', completed: false, completedAt: null, remarks: '', attachmentName: null },
      ],
      generatedAt: `${weekAgo}T03:00:00Z`,
      reviewedById: null,
      reviewedAt: null,
    },
    {
      id: 'CHK-508',
      responsibilityId: 'RR-206',
      title: 'Daily Customer Follow-up & Enquiry Desk',
      departmentId: 'dept-crm',
      assignedEmployeeId: 'VST-013',
      frequency: 'Daily',
      periodKey: today,
      dueDate: today,
      status: 'Completed',
      items: [
        { id: 'ri17', label: 'Acknowledge all new portal enquiries.', completed: true, completedAt: `${today}T05:45:00Z`, remarks: '9 enquiries called.', attachmentName: null },
        { id: 'ri18', label: 'Follow up on overdue installment reminders.', completed: true, completedAt: `${today}T06:20:00Z`, remarks: '4 buyers scheduled NEFT.', attachmentName: null },
        { id: 'ri19', label: 'Log post-visit buyer feedback notes.', completed: true, completedAt: `${today}T07:05:00Z`, remarks: 'Updated CRM sheet.', attachmentName: null },
      ],
      generatedAt: `${today}T03:00:00Z`,
      reviewedById: null,
      reviewedAt: null,
    },
    {
      id: 'CHK-509',
      responsibilityId: 'RR-207',
      title: 'Weekly Channel Partner & Lead Analytics',
      departmentId: 'dept-mkt',
      assignedEmployeeId: 'VST-008',
      frequency: 'Weekly',
      periodKey: weekKey,
      dueDate: nextWeek,
      status: 'Not Started',
      items: [
        { id: 'ri20', label: 'Compile digital lead CPL & conversion rate.', completed: false, completedAt: null, remarks: '', attachmentName: null },
        { id: 'ri21', label: 'Verify channel partner site visit tags.', completed: false, completedAt: null, remarks: '', attachmentName: null },
        { id: 'ri22', label: 'Submit weekly marketing summary to GM.', completed: false, completedAt: null, remarks: '', attachmentName: null },
      ],
      generatedAt: `${weekAgo}T03:00:00Z`,
      reviewedById: null,
      reviewedAt: null,
    },
  ];

  // Build attendance records for past 5 days + today
  const attendanceRecords: AttendanceRecord[] = [];
  const pastDates = [addDays(today, -4), addDays(today, -3), twoDaysAgo, yesterday];
  for (const emp of employees) {
    for (const d of pastDates) {
      const isLeave = emp.id === 'VST-011' && d === yesterday;
      const isHalf = emp.id === 'VST-010' && d === twoDaysAgo;
      attendanceRecords.push({
        id: `ATT-${emp.id}-${d}`,
        employeeId: emp.id,
        departmentId: emp.departmentId,
        date: d,
        checkInTime: isLeave ? null : `${d}T03:45:00Z`, // 09:15 IST
        checkOutTime: isLeave ? null : isHalf ? `${d}T08:15:00Z` : `${d}T12:45:00Z`,
        workingMinutes: isLeave ? 0 : isHalf ? 270 : 540,
        status: isLeave ? 'On Leave' : isHalf ? 'Half Day' : 'Present',
        correctedById: null,
        correctionReason: null,
        leaveType: isLeave ? 'Casual Leave' : null,
      });
    }
    // Today's records (leave VST-012 & VST-006 checked in, VST-001/002/003/etc checked in, leave VST-011 On Leave, VST-014 not yet checked in so demo users can test Check In!)
    if (emp.id === 'VST-011') {
      attendanceRecords.push({
        id: `ATT-${emp.id}-${today}`,
        employeeId: emp.id,
        departmentId: emp.departmentId,
        date: today,
        checkInTime: null,
        checkOutTime: null,
        workingMinutes: 0,
        status: 'On Leave',
        correctedById: 'VST-005',
        correctionReason: 'Approved sick leave',
        leaveType: 'Sick Leave',
      });
    } else if (emp.id !== 'VST-012' && emp.id !== 'VST-014') {
      attendanceRecords.push({
        id: `ATT-${emp.id}-${today}`,
        employeeId: emp.id,
        departmentId: emp.departmentId,
        date: today,
        checkInTime: `${today}T03:48:00Z`,
        checkOutTime: null,
        workingMinutes: 0,
        status: 'Present',
        correctedById: null,
        correctionReason: null,
        leaveType: null,
      });
    }
  }

  const notifications: NotificationItem[] = [
    {
      id: 'NTF-001',
      recipientId: 'VST-001',
      title: 'Private MD Task Due Tomorrow',
      description: 'TSK-1001: Saravanampatti Land Parcel Board Valuation is due tomorrow.',
      module: 'Tasks',
      entityType: 'task',
      entityId: 'TSK-1001',
      isRead: false,
      createdAt: nowIso,
    },
    {
      id: 'NTF-002',
      recipientId: 'VST-002',
      title: 'Overdue Task Alert: Finance & Accounts',
      description: 'TSK-1004 (Q3 RERA Escrow & Contractor Milestone Audit) passed due date.',
      module: 'Tasks',
      entityType: 'task',
      entityId: 'TSK-1004',
      isRead: false,
      createdAt: nowIso,
    },
    {
      id: 'NTF-003',
      recipientId: 'VST-002',
      title: 'Task Pending Review: Technical',
      description: 'TSK-1005 (Structural MEP Clash Resolution) was submitted for GM review.',
      module: 'Tasks',
      entityType: 'task',
      entityId: 'TSK-1005',
      isRead: false,
      createdAt: nowIso,
    },
    {
      id: 'NTF-004',
      recipientId: 'VST-006',
      title: 'Daily R&R Checklist Available',
      description: 'CHK-503: Daily Site Progress & Contractor Review generated for today.',
      module: 'R&R',
      entityType: 'checklist',
      entityId: 'CHK-503',
      isRead: false,
      createdAt: nowIso,
    },
    {
      id: 'NTF-005',
      recipientId: 'VST-012',
      title: 'Task Deadline Today',
      description: 'TSK-1003: Complete Site Inspection — Prakriti Tower B Pouring is due today.',
      module: 'Tasks',
      entityType: 'task',
      entityId: 'TSK-1003',
      isRead: false,
      createdAt: nowIso,
    },
    {
      id: 'NTF-006',
      recipientId: 'VST-012',
      title: 'Prior Checklist Marked Missed',
      description: 'CHK-502 from yesterday had incomplete items past cutoff.',
      module: 'R&R',
      entityType: 'checklist',
      entityId: 'CHK-502',
      isRead: false,
      createdAt: nowIso,
    },
  ];

  const auditLogs: AuditLog[] = [
    {
      id: 'AUD-101',
      userId: 'VST-001',
      action: 'Organization Initialized',
      entityType: 'organization',
      entityId: 'VESTA-CBE',
      previousValue: null,
      newValue: '6 departments and 14 employees configured',
      timestamp: weekAgo,
    },
    {
      id: 'AUD-102',
      userId: 'VST-002',
      action: 'Task Assigned',
      entityType: 'task',
      entityId: 'TSK-1003',
      previousValue: null,
      newValue: 'Assigned to VST-012 (Saravanan Muthusamy)',
      timestamp: twoDaysAgo,
    },
    {
      id: 'AUD-103',
      userId: 'VST-006',
      action: 'Checklist Completed',
      entityType: 'checklist',
      entityId: 'CHK-501',
      previousValue: 'In Progress',
      newValue: 'Completed (4/4 items)',
      timestamp: `${yesterday}T18:00:00Z`,
    },
    {
      id: 'AUD-104',
      userId: 'VST-003',
      action: 'Task Reopened',
      entityType: 'task',
      entityId: 'TSK-1008',
      previousValue: 'Completed',
      newValue: 'Reopened for 6 new technicians',
      timestamp: yesterday,
    },
  ];

  const settings: OrganizationSettings = {
    orgName: 'Vesta',
    tagline: 'One Organization. One Platform. Complete Control.',
    location: 'Coimbatore, Tamil Nadu, India',
    contactEmail: 'operations@vesta.in',
    contactPhone: '+91 422 254 8800',
    timezone: 'Asia/Kolkata',
    dateFormat: 'DD MMM YYYY',
    orgSecretCode: 'VESTA-2026',
    taskDefaults: {
      defaultPriority: 'Medium',
      defaultVisibility: 'Organization-wide',
      requireReview: false,
      reminderHoursBefore: 24,
      autoEscalateOverdueToGM: true,
    },
    rrDefaults: {
      cutoffTime: '19:30',
      autoMarkMissed: true,
      requireManagerReview: false,
    },
    attendanceDefaults: {
      workStartTime: '09:30',
      workEndTime: '18:30',
      weeklyOffDay: 'Sunday',
      allowSelfCheckIn: true,
    },
  };

  return {
    roles,
    departments,
    employees,
    tasks,
    rrTemplates,
    responsibilities,
    checklistInstances,
    attendanceRecords,
    notifications,
    auditLogs,
    settings,
    counters: {
      employeeSeq: 14,
      taskSeq: 1008,
      rrSeq: 207,
      checklistSeq: 509,
      auditSeq: 104,
      notifSeq: 6,
    },
  };
}

const DATA_DIR = path.resolve(process.cwd(), 'data');
const DB_FILE = path.join(DATA_DIR, 'vesta-store.json');

let dbCache: VestaDatabase | null = null;

export function getDb(): VestaDatabase {
  if (dbCache) return dbCache;
  try {
    if (fs.existsSync(DB_FILE)) {
      const raw = fs.readFileSync(DB_FILE, 'utf-8');
      dbCache = JSON.parse(raw) as VestaDatabase;
      return dbCache;
    }
  } catch {
    // Fallback to fresh seed if read fails
  }
  dbCache = createInitialSeed();
  saveDb();
  return dbCache;
}

export function saveDb(): void {
  if (!dbCache) return;
  try {
    if (!fs.existsSync(DATA_DIR)) {
      fs.mkdirSync(DATA_DIR, { recursive: true });
    }
    fs.writeFileSync(DB_FILE, JSON.stringify(dbCache, null, 2), 'utf-8');
  } catch {
    // Keep running cleanly in memory if filesystem is read-only
  }
}

export function addAuditLog(
  userId: string,
  action: string,
  entityType: string,
  entityId: string,
  previousValue: string | null,
  newValue: string | null,
): AuditLog {
  const db = getDb();
  db.counters.auditSeq += 1;
  const entry: AuditLog = {
    id: `AUD-${db.counters.auditSeq}`,
    userId,
    action,
    entityType,
    entityId,
    previousValue,
    newValue,
    timestamp: new Date().toISOString(),
  };
  db.auditLogs.unshift(entry);
  saveDb();
  return entry;
}

export function addNotification(
  recipientId: string,
  title: string,
  description: string,
  module: NotificationItem['module'],
  entityType: string,
  entityId: string,
): NotificationItem {
  const db = getDb();
  db.counters.notifSeq += 1;
  const item: NotificationItem = {
    id: `NTF-${String(db.counters.notifSeq).padStart(3, '0')}`,
    recipientId,
    title,
    description,
    module,
    entityType,
    entityId,
    isRead: false,
    createdAt: new Date().toISOString(),
  };
  db.notifications.unshift(item);
  saveDb();
  return item;
}

/**
 * CRITICAL PRIVACY & RBAC RULE (README Section 4.1 & Rule 6):
 * "All Tasks can be viewed by others except MD Task."
 * MD-private tasks must ONLY be accessible to the MD (or explicit MD role),
 * never to GM, HODs, or Employees across listings, details, search, metrics, or exports.
 */
export function canUserViewTask(user: Employee, task: TaskItem): boolean {
  if (task.visibility === 'MD-private') {
    return user.roleId === 'md' && (task.assignedToId === user.id || task.assignedById === user.id);
  }
  if (user.roleId === 'md' || user.roleId === 'gm') {
    return true;
  }
  if (task.visibility === 'Organization-wide') {
    return true;
  }
  if (task.visibility === 'Department-only') {
    return (
      user.departmentId === task.departmentId ||
      user.departmentId === task.relatedDepartmentId ||
      task.assignedToId === user.id ||
      task.assignedById === user.id ||
      task.reviewerId === user.id
    );
  }
  // Assigned users only
  return (
    task.assignedToId === user.id ||
    task.assignedById === user.id ||
    task.reviewerId === user.id
  );
}

export function userHasPermission(user: Employee, permission: PermissionKey): boolean {
  const db = getDb();
  const role = db.roles.find((r) => r.id === user.roleId);
  if (!role) return false;
  return role.permissions.includes(permission);
}

export function isTaskOverdue(task: TaskItem, todayStr: string): boolean {
  if (task.status === 'Completed' || task.status === 'Cancelled') return false;
  return task.dueDate < todayStr;
}

export function runIdempotentChecklistGeneration(targetDate: string): { createdCount: number } {
  const db = getDb();
  let createdCount = 0;

  for (const resp of db.responsibilities) {
    if (resp.status !== 'Active') continue;
    if (resp.effectiveStartDate > targetDate) continue;
    if (resp.endDate && resp.endDate < targetDate) continue;

    const periodKey = getPeriodKey(resp.frequency, targetDate);
    const exists = db.checklistInstances.some(
      (c) => c.responsibilityId === resp.id && c.periodKey === periodKey,
    );
    if (exists) continue;

    db.counters.checklistSeq += 1;
    const dueDate =
      resp.frequency === 'Daily'
        ? targetDate
        : resp.frequency === 'Weekly'
          ? addDays(targetDate, 6)
          : `${targetDate.slice(0, 7)}-28`;

    const newInst: ChecklistInstance = {
      id: `CHK-${db.counters.checklistSeq}`,
      responsibilityId: resp.id,
      title: resp.title,
      departmentId: resp.departmentId,
      assignedEmployeeId: resp.assignedEmployeeId,
      frequency: resp.frequency,
      periodKey,
      dueDate,
      status: 'Not Started',
      items: resp.checklistItems.map((it) => ({
        id: it.id,
        label: it.label,
        completed: false,
        completedAt: null,
        remarks: '',
        attachmentName: null,
      })),
      generatedAt: new Date().toISOString(),
      reviewedById: null,
      reviewedAt: null,
    };
    db.checklistInstances.unshift(newInst);
    createdCount += 1;

    addNotification(
      resp.assignedEmployeeId,
      `${resp.frequency} Checklist Generated`,
      `${newInst.id}: ${resp.title} (${periodKey}) is ready for completion.`,
      'R&R',
      'checklist',
      newInst.id,
    );
  }

  if (createdCount > 0) {
    saveDb();
  }
  return { createdCount };
}
