export type RoleCode = 'md' | 'gm' | 'hod' | 'employee' | string;

export type PermissionKey =
  | 'dashboard:view'
  | 'departments:view'
  | 'departments:manage'
  | 'employees:view'
  | 'employees:manage'
  | 'roles:manage'
  | 'tasks:view_all'
  | 'tasks:create'
  | 'tasks:assign'
  | 'tasks:update'
  | 'tasks:review'
  | 'tasks:delete'
  | 'rr:manage'
  | 'rr:complete'
  | 'rr:review'
  | 'rr:monitor'
  | 'attendance:self'
  | 'attendance:manage'
  | 'reports:view'
  | 'reports:export'
  | 'settings:manage'
  | 'audit:view';

export interface RoleDefinition {
  id: RoleCode;
  name: string;
  description: string;
  permissions: PermissionKey[];
  isSystem: boolean;
}

export interface Department {
  id: string;
  code: string;
  name: string;
  headEmployeeId: string | null;
  description: string;
  active: boolean;
  createdAt: string;
  updatedAt: string;
}

export interface Employee {
  id: string; // e.g. VST-001
  fullName: string;
  email: string;
  username: string;
  mobile: string;
  departmentId: string | null; // null for MD/GM
  designation: string;
  reportingManagerId: string | null;
  roleId: RoleCode;
  joiningDate: string;
  status: 'Active' | 'Inactive';
  password?: string;
}

export type TaskVisibility =
  | 'Organization-wide'
  | 'Department-only'
  | 'Assigned users only'
  | 'MD-private';

export type TaskStatus =
  | 'Assigned'
  | 'Acknowledged'
  | 'In Progress'
  | 'Pending Review'
  | 'Completed'
  | 'Reopened'
  | 'Cancelled';

export type TaskPriority = 'Low' | 'Medium' | 'High' | 'Critical';

export interface TaskChecklistItem {
  id: string;
  label: string;
  completed: boolean;
  completedAt: string | null;
}

export interface TaskAttachment {
  id: string;
  name: string;
  size: string;
  uploadedBy: string;
  uploadedAt: string;
}

export interface TaskComment {
  id: string;
  authorId: string;
  text: string;
  createdAt: string;
}

export interface TaskActivityLog {
  id: string;
  userId: string;
  action: string;
  detail: string;
  timestamp: string;
}

export interface TaskItem {
  id: string; // e.g. TSK-1001
  title: string;
  description: string;
  departmentId: string;
  relatedDepartmentId: string | null;
  assignedById: string;
  assignedToId: string;
  reviewerId: string | null;
  priority: TaskPriority;
  startDate: string;
  dueDate: string;
  status: TaskStatus;
  visibility: TaskVisibility;
  projectReference: string;
  parentTaskId: string | null;
  recurrence: string;
  remarks: string;
  checklist: TaskChecklistItem[];
  attachments: TaskAttachment[];
  comments: TaskComment[];
  activityLogs: TaskActivityLog[];
  createdAt: string;
  updatedAt: string;
  completedAt: string | null;
}

export type RRFrequency = 'Daily' | 'Weekly' | 'Monthly' | 'Quarterly' | 'Custom';

export interface RRTemplate {
  id: string;
  title: string;
  description: string;
  departmentId: string;
  frequency: RRFrequency;
  checklistItems: string[];
  active: boolean;
}

export interface Responsibility {
  id: string; // e.g. RR-201
  templateId: string | null;
  title: string;
  description: string;
  departmentId: string;
  assignedRoleId: RoleCode;
  assignedEmployeeId: string;
  reviewerId: string | null;
  frequency: RRFrequency;
  effectiveStartDate: string;
  endDate: string | null;
  checklistItems: { id: string; label: string }[];
  status: 'Active' | 'Inactive';
  createdAt: string;
}

export type ChecklistStatus =
  | 'Not Started'
  | 'In Progress'
  | 'Completed'
  | 'Missed'
  | 'Pending Review';

export interface ChecklistResponseItem {
  id: string;
  label: string;
  completed: boolean;
  completedAt: string | null;
  remarks: string;
  attachmentName: string | null;
}

export interface ChecklistInstance {
  id: string; // e.g. CHK-501
  responsibilityId: string;
  title: string;
  departmentId: string;
  assignedEmployeeId: string;
  frequency: RRFrequency;
  periodKey: string; // e.g. 2026-11-18, 2026-W47, 2026-11
  dueDate: string;
  status: ChecklistStatus;
  items: ChecklistResponseItem[];
  generatedAt: string;
  reviewedById: string | null;
  reviewedAt: string | null;
}

export type AttendanceStatus =
  | 'Present'
  | 'Absent'
  | 'Half Day'
  | 'On Leave'
  | 'Holiday'
  | 'Weekly Off';

export interface AttendanceRecord {
  id: string;
  employeeId: string;
  departmentId: string | null;
  date: string; // YYYY-MM-DD
  checkInTime: string | null;
  checkOutTime: string | null;
  workingMinutes: number;
  status: AttendanceStatus;
  correctedById: string | null;
  correctionReason: string | null;
  leaveType: string | null;
}

export interface NotificationItem {
  id: string;
  recipientId: string;
  title: string;
  description: string;
  module: 'Tasks' | 'R&R' | 'Attendance' | 'System';
  entityType: string;
  entityId: string;
  isRead: boolean;
  createdAt: string;
}

export interface AuditLog {
  id: string;
  userId: string;
  action: string;
  entityType: string;
  entityId: string;
  previousValue: string | null;
  newValue: string | null;
  timestamp: string;
}

export interface OrganizationSettings {
  orgName: string;
  tagline: string;
  location: string;
  contactEmail: string;
  contactPhone: string;
  timezone: string;
  dateFormat: string;
  orgSecretCode: string;
  taskDefaults: {
    defaultPriority: TaskPriority;
    defaultVisibility: TaskVisibility;
    requireReview: boolean;
    reminderHoursBefore: number;
    autoEscalateOverdueToGM: boolean;
  };
  rrDefaults: {
    cutoffTime: string;
    autoMarkMissed: boolean;
    requireManagerReview: boolean;
  };
  attendanceDefaults: {
    workStartTime: string;
    workEndTime: string;
    weeklyOffDay: string;
    allowSelfCheckIn: boolean;
  };
}

export interface DashboardSummary {
  role: RoleCode;
  cards: {
    label: string;
    value: string | number;
    subtext: string;
    tone?: 'neutral' | 'success' | 'warning' | 'danger';
  }[];
  departmentPerformance: {
    departmentId: string;
    departmentName: string;
    managerName: string;
    totalTasks: number;
    completedTasks: number;
    pendingTasks: number;
    overdueTasks: number;
    rrCompletionRate: number;
    attendanceRate: number;
  }[];
  recentTasks: TaskItem[];
  overdueTasks: TaskItem[];
  recentActivity: AuditLog[];
  attendanceSummary: {
    present: number;
    absent: number;
    onLeave: number;
    halfDay: number;
    totalActive: number;
    rate: number;
  };
}
