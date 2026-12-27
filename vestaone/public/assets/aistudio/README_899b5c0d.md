# VestaOne
## Enterprise Operations & Workforce Management Platform

**Tagline:** One Organization. One Platform. Complete Control.

- **Organization:** Vesta
- **Location:** Coimbatore, Tamil Nadu, India
- **Category:** Enterprise Operations & Workforce Management
- **Document:** Product Requirements & AI Development Specification
- **Version:** 1.0

---

## 1. Project Overview

VestaOne is a centralized Enterprise Operations and Workforce Management Platform designed for Vesta, a real estate organization based in Coimbatore, Tamil Nadu, India.

The platform aims to digitize and automate the company's internal management operations, including:

- Organizational hierarchy and employee management.
- Department-wise task assignment and tracking.
- Roles & Responsibilities (R&R) management.
- Recurring responsibility checklists.
- Employee attendance management.
- Department performance monitoring.
- Management-level reporting and visibility.
- Notifications, reminders and overdue task tracking.

The system will provide a unified platform for the Managing Director (MD), General Manager (GM), Department Heads (HODs), Managers and Employees.

The main objective is to ensure that every employee understands their responsibilities, every assigned task is tracked, and management can monitor organizational progress without depending on manual follow-ups.

## 2. Business Understanding

### 2.1 Organization Structure

Based on the client's initial requirement document, Vesta has the following organizational structure.

**Top-level management:**

1. MD – Managing Director
2. GM – General Manager

**Department Managers / HODs:**

| No. | Department | Designation |
|---|---|---|
| 01 | HR & Admin | Manager / HOD |
| 02 | Finance & Accounts | Manager / HOD |
| 03 | Technical | Manager / HOD |
| 04 | Project Development | Manager / HOD |
| 05 | CRM | Manager / HOD |
| 06 | Marketing & Channel Partner | Manager / HOD |

Each department should be independently configurable. The system must not hardcode department names or employee responsibilities into the application. Administrators should be able to add, edit, deactivate and manage departments and their employees.

### 2.2 Organizational Hierarchy

The initial proposed reporting hierarchy is:

```text
MD
└── GM
    ├── HR & Admin Manager
    ├── Finance & Accounts Manager
    ├── Technical Manager
    ├── Project Development Manager
    ├── CRM Manager
    └── Marketing & Channel Partner Manager
```

Each department may have multiple employees reporting to its HOD. The system should support additional reporting levels when required.

**Important:** The exact reporting relationships and whether managers can independently assign tasks to their employees must be confirmed with Vesta before finalizing permissions.

## 3. Core Application Modules

| Module | Purpose |
|---|---|
| Authentication | Secure login and session management |
| Organization Management | Manage departments, employees and hierarchy |
| Role & Permission Management | Control access based on organizational roles |
| Dashboard | Role-based organizational overview |
| Task Management | Create, assign, track and complete tasks |
| R&R Management | Manage Roles & Responsibilities |
| Checklist Management | Track recurring responsibilities |
| Attendance Management | Employee attendance and working records |
| Notifications | Task reminders and management alerts |
| Reports & Analytics | Monitor performance and operational progress |
| Settings | Configure organization-wide application settings |
| Audit Logs | Track important user actions and changes |

## 4. User Roles & Access Management

The system must use role-based access control (RBAC). A user should only be able to perform actions permitted by their assigned role and reporting hierarchy.

### 4.1 MD – Managing Director

The MD has the highest management-level access.

**Responsibilities**

- View overall organizational performance.
- Monitor all departments.
- View department managers and employees.
- Review task completion.
- Monitor R&R compliance.
- Review attendance.
- Create and assign tasks.
- Monitor overdue tasks.
- View management reports.
- Configure organization-wide settings where authorized.

**Dashboard pages**

1. Executive Dashboard
2. Department Overview
3. Task Management
4. R&R Overview
5. Attendance Overview
6. Employee Directory
7. Reports & Analytics
8. Notifications
9. Settings

**Special privacy rule**

The client's document states: "All Tasks can be viewed by others except MD Task."

Therefore:

- MD tasks must be private from other users.
- Other authorized users must not access MD's private tasks.
- The MD should be able to access their own tasks.
- General organizational tasks should follow the configured visibility rules.

Do not assume that MD-private tasks are the same as all tasks created by the MD. Implement an explicit task visibility setting to support the intended policy.

### 4.2 GM – General Manager

The GM acts as the central operational management role.

**Responsibilities**

- Monitor all six departments.
- View department-wise performance.
- Assign tasks to department managers.
- Track pending and completed tasks.
- Review R&R checklists.
- Monitor employee attendance.
- Identify delayed work.
- Follow up with department managers.
- View reports and organizational activity.

**Dashboard pages**

1. GM Dashboard
2. Department Management
3. Task Management
4. R&R Monitoring
5. Attendance Monitoring
6. Employee Directory
7. Reports
8. Notifications

### 4.3 Department Manager / HOD

Each department manager should have an independent dashboard.

The client's document explicitly mentions three sections inside each manager's dashboard:

1. Tasks
2. R&R – Checklist
3. Attendance

**Responsibilities**

- View department information.
- Receive tasks from authorized management users.
- Create and assign tasks to department employees, if permitted.
- Monitor employee task completion.
- Manage department responsibilities.
- Review recurring checklists.
- Monitor department attendance.
- Report task progress.
- Escalate issues to the GM.

**Dashboard pages**

1. Department Dashboard
2. My Tasks
3. Team Tasks
4. R&R Management
5. R&R Checklist
6. Department Attendance
7. Team Members
8. Department Reports
9. Notifications

### 4.4 Employee

Employees should have a simplified interface focused on their assigned work.

**Responsibilities**

- View assigned tasks.
- View task descriptions and deadlines.
- Update task progress.
- Complete assigned tasks.
- Add remarks and supporting attachments.
- View assigned R&R responsibilities.
- Complete daily, weekly and monthly checklists.
- Check attendance.
- View notifications.

**Dashboard pages**

1. Employee Dashboard
2. My Tasks
3. My Responsibilities
4. My Checklist
5. My Attendance
6. Notifications
7. My Profile

## 5. Detailed Module Specifications

# MODULE 01 – Authentication & User Management

### Purpose

Provide secure access to VestaOne based on the user's organizational role.

### 1.1 Login Page

**Required fields**

- Email / Username
- Password
- Remember Me
- Forgot Password
- Login button

**Expected behavior**

1. User enters credentials.
2. System validates the credentials.
3. System identifies the user's role and department.
4. System checks whether the account is active.
5. System redirects the user to the appropriate dashboard.
6. Unauthorized users must not access protected pages.

### 1.2 User Management Page

Accessible to authorized administrators.

**Features**

- Add employee.
- Edit employee information.
- Assign department.
- Assign designation.
- Assign reporting manager.
- Assign application role.
- Activate / deactivate account.
- Reset password.
- View employee details.

**Employee fields**

- Employee ID
- Full Name
- Email
- Mobile Number
- Department
- Designation
- Reporting Manager
- Joining Date
- Account Status

Employee IDs should be system-generated and unique.

### 1.3 Employee Profile Page

Display:

- Personal information.
- Department.
- Designation.
- Reporting manager.
- Assigned tasks.
- R&R responsibilities.
- Attendance summary.
- Employment status.

# MODULE 02 – Organization Management

### Purpose

Provide a centralized location to manage Vesta's organizational structure.

### 2.1 Organization Overview

Display:

- Total departments.
- Total managers.
- Total employees.
- Active employees.
- Inactive employees.
- Department-wise employee distribution.

### 2.2 Department Management

**Features**

- Create department.
- Edit department.
- Assign department head.
- Add department description.
- View employees.
- Activate / deactivate department.

**Initial departments**

1. HR & Admin
2. Finance & Accounts
3. Technical
4. Project Development
5. CRM
6. Marketing & Channel Partner

The system must support adding more departments later.

### 2.3 Organizational Hierarchy Page

Display the reporting structure in a visual tree.

**Features**

- Expand and collapse hierarchy.
- View employee information.
- View reporting manager.
- Navigate to department details.
- Filter by department.

# MODULE 03 – Role & Permission Management

### Purpose

Control what each user can view, create, edit, assign, approve and delete.

### 3.1 Roles Management

Initial roles:

- Managing Director
- General Manager
- Department Manager / HOD
- Employee

**Features**

- Create roles.
- Edit roles.
- Assign permissions.
- View users assigned to a role.

### 3.2 Permissions Management

| Category | Example permissions |
|---|---|
| Dashboard | View dashboard |
| Employees | View, create, edit |
| Departments | View, manage |
| Tasks | Create, assign, update, delete |
| R&R | Create, assign, edit |
| Checklists | View, complete, review |
| Attendance | View, record, manage |
| Reports | View, export |
| Settings | Configure application |

Each module should support granular permissions.

### 3.3 Task Visibility Permissions

Implement the client's task visibility rule.

The general task visibility policy should allow other authorized users to view tasks, except tasks designated as MD-private.

Suggested visibility types:

- Organization-wide
- Department-only
- Assigned users only
- MD-private

The default behavior must be confirmed with the client.

All visibility restrictions must be enforced by the backend, not just by hiding frontend elements.

# MODULE 04 – Role-Based Dashboards

Each role must have its own dashboard. The dashboard should show only relevant information based on the user's access permissions.

### 4.1 MD Dashboard

**Summary cards**

- Total Departments
- Total Employees
- Total Active Tasks
- Completed Tasks
- Pending Tasks
- Overdue Tasks
- Overall R&R Completion
- Today's Attendance

**Dashboard sections**

**Department Performance**

Display all six departments with:

- Department name.
- Department manager.
- Total tasks.
- Completed tasks.
- Pending tasks.
- Overdue tasks.
- R&R completion percentage.

**Task Overview**

Display recent tasks, high-priority tasks, overdue tasks and completed tasks.

**R&R Overview**

Display department-wise responsibility completion.

**Attendance Overview**

Display present employees, absent employees, employees on leave and attendance percentage.

**Recent Activity**

Display important organizational activities.

### 4.2 GM Dashboard

**Summary cards**

- Total Departments.
- Total HODs.
- Total Employees.
- Tasks Assigned.
- Tasks Completed.
- Tasks Pending.
- Tasks Overdue.
- Attendance Today.

**Main sections**

- Department performance comparison.
- HOD task completion.
- Department-wise R&R compliance.
- Attendance overview.
- Recent task assignments.
- Pending approvals, if approval workflows are enabled.
- Overdue task alerts.

### 4.3 Manager Dashboard

Each HOD should see their own department's information.

**Summary cards**

- My Assigned Tasks.
- Completed Tasks.
- Pending Tasks.
- Overdue Tasks.
- R&R Completion.
- Team Attendance.

**Main sections**

- My Tasks: tasks assigned to the manager.
- Team Tasks: tasks assigned to employees in the department, subject to permissions.
- R&R Checklist: department-specific responsibilities and their completion status.
- Attendance: department employee attendance.
- Team Performance: employee-wise task and checklist completion.

### 4.4 Employee Dashboard

**Summary cards**

- My Total Tasks.
- Pending Tasks.
- Completed Tasks.
- Overdue Tasks.
- Today's R&R Checklist.
- Attendance Status.

**Main sections**

- Today's assigned tasks.
- Upcoming deadlines.
- Daily responsibilities.
- Weekly responsibilities.
- Recent activity.
- Notifications.

# MODULE 05 – Task Management

### Purpose

Create a centralized task assignment and tracking system. This is one of the most important modules of VestaOne.

### 5.1 Task Management Page

The page should display tasks in a structured table.

**Table columns**

- Task ID
- Task Title
- Assigned By
- Assigned To
- Department
- Priority
- Start Date
- Due Date
- Status
- Visibility
- Actions

**Filters**

- Department.
- Assigned By.
- Assigned To.
- Status.
- Priority.
- Due Date.
- Overdue.
- Date Range.

**Task statuses**

- Assigned
- Acknowledged
- In Progress
- Pending Review
- Completed
- Reopened
- Cancelled

The exact status workflow should be configurable.

### 5.2 Create Task Page / Modal

**Required fields**

- Task Title.
- Task Description.
- Department.
- Assigned To.
- Priority.
- Start Date.
- Due Date.
- Task Checklist.
- Attachments.
- Visibility.
- Remarks.

**Optional fields**

- Parent Task.
- Project Reference.
- Related Department.
- Reviewer.
- Recurrence.

**Task assignment workflow**

1. Authorized user opens Task Management.
2. Clicks Create Task.
3. Enters task details.
4. Selects department.
5. Selects employee or manager.
6. Sets priority and deadline.
7. Selects task visibility.
8. Saves the task.
9. Assigned user receives a notification.
10. Task appears in the assigned user's dashboard.

### 5.3 Task Details Page

Display:

- Task information.
- Task description.
- Assigned by.
- Assigned to.
- Department.
- Priority.
- Start date.
- Due date.
- Current status.
- Checklist.
- Attachments.
- Comments.
- Activity history.

**Task checklist example**

Task: Complete Site Inspection

- [ ] Visit construction site.
- [ ] Inspect the building progress.
- [ ] Capture site photographs.
- [ ] Prepare inspection report.
- [ ] Submit report to manager.

The user should be able to update checklist items. The system should calculate task checklist completion automatically.

### 5.4 My Tasks Page

Every user should have a personal task page.

**Features**

- View assigned tasks.
- View upcoming deadlines.
- Filter tasks.
- Update status.
- Update progress.
- Add remarks.
- Upload supporting documents.
- Mark task complete.

### 5.5 Team Tasks Page

Available to authorized managers.

**Features**

- View employee tasks.
- Monitor task status.
- Identify overdue work.
- Review completion.
- Provide comments.
- Reassign tasks when permitted.

### 5.6 Task Completion and Review

Suggested workflow:

Assigned → Acknowledged → In Progress → Pending Review → Completed

If a review is required, the authorized reviewer can:

- Approve completion.
- Reject completion.
- Request additional information.
- Reopen the task.

Do not require approval for every task unless Vesta confirms this requirement.

### 5.7 Task Activity History

Every important task update should be recorded.

Examples:

- Task created.
- Task assigned.
- Deadline changed.
- Priority changed.
- Status updated.
- Checklist completed.
- Attachment uploaded.
- Task approved.
- Task reopened.

The activity history should include user, timestamp and action.

# MODULE 06 – Roles & Responsibilities (R&R)

### Purpose

Manage the recurring responsibilities assigned to each department and employee.

R&R stands for Roles & Responsibilities.

This module is different from normal task management.

A task is generally an assigned piece of work with a deadline. R&R defines the ongoing responsibilities that a person is expected to perform as part of their role.

### 6.1 R&R Management Page

Authorized management users should be able to:

- Create responsibility templates.
- Assign responsibilities to departments.
- Assign responsibilities to managers.
- Assign responsibilities to employees.
- Edit responsibility descriptions.
- Configure frequency.
- Configure checklist items.
- Activate / deactivate responsibilities.

**Responsibility fields**

- Responsibility ID.
- Responsibility Title.
- Description.
- Department.
- Assigned Role.
- Assigned Employee.
- Frequency.
- Effective Start Date.
- End Date.
- Checklist Items.
- Reviewer.
- Status.

**Frequency options**

- Daily.
- Weekly.
- Monthly.
- Quarterly.
- Custom.

### 6.2 Department-wise R&R Templates

The application should support separate responsibility templates for each department.

The following are illustrative examples only. Actual responsibilities must come from Vesta.

**HR & Admin**

- Employee attendance monitoring.
- Leave management.
- Employee documentation.
- Recruitment updates.

**Finance & Accounts**

- Payment tracking.
- Expense monitoring.
- Accounts reconciliation.
- Financial reporting.

**Technical**

- Technical work monitoring.
- Technical issue tracking.
- System maintenance.
- Technical reporting.

**Project Development**

- Site progress monitoring.
- Construction milestone tracking.
- Contractor coordination.
- Material requirement updates.

**CRM**

- Customer enquiry monitoring.
- Customer follow-ups.
- Customer communication.
- Customer feedback tracking.

**Marketing & Channel Partner**

- Marketing activity monitoring.
- Campaign updates.
- Channel partner coordination.
- Lead generation reporting.

These examples must never be treated as official Vesta responsibilities without client approval.

### 6.3 R&R Assignment Page

The authorized user should be able to:

1. Select a department.
2. Select a role or employee.
3. Select an existing responsibility template or create a new one.
4. Configure frequency.
5. Add checklist items.
6. Set effective dates.
7. Assign the responsibility.
8. Save and activate it.

### 6.4 R&R Checklist Page

This page is where users complete their assigned recurring responsibilities.

**Example: Project Development Manager – Daily Checklist**

- [ ] Review construction progress.
- [ ] Check contractor updates.
- [ ] Verify material requirements.
- [ ] Submit daily progress report.

Each item should support:

- Completion status.
- Completion timestamp.
- Remarks.
- Supporting attachment, where required.

**Checklist completion statuses**

- Not Started.
- In Progress.
- Completed.
- Missed.
- Pending Review, if configured.

### 6.5 Recurring Checklist Automation

This is a key automation requirement.

The system should automatically generate checklist instances based on the responsibility frequency.

**Example: Daily Site Progress Review**

- Generate the checklist for the relevant date.
- Display it on the assigned user's dashboard.
- Allow the user to update individual checklist items.
- Record completion timestamps.
- Mark incomplete items as missed after the configured cutoff.
- Preserve historical checklist records.

For weekly responsibilities, generate the checklist according to the configured weekday.

For monthly responsibilities, generate it according to the configured date or schedule.

The system must not overwrite previous checklist completion history when generating a new period.

### 6.6 R&R Monitoring Page

Available to authorized management users.

Display:

- Department.
- Employee.
- Responsibility.
- Frequency.
- Total checklist items.
- Completed items.
- Pending items.
- Missed items.
- Completion percentage.

**Filters**

- Department.
- Employee.
- Responsibility.
- Date range.
- Frequency.
- Completion status.

# MODULE 07 – Attendance Management

### Purpose

Manage employee attendance and provide management-level attendance visibility.

### 7.1 Employee Attendance Page

Display:

- Employee name.
- Employee ID.
- Department.
- Date.
- Check-in time.
- Check-out time.
- Attendance status.
- Working duration.

**Suggested statuses**

- Present.
- Absent.
- Half Day.
- On Leave.
- Holiday.
- Weekly Off.

### 7.2 Attendance Check-in / Check-out

**Suggested workflow**

1. Employee logs in.
2. Opens Attendance.
3. Clicks Check In.
4. System records the date and time.
5. Employee works during the day.
6. Employee clicks Check Out.
7. System calculates working duration.
8. Attendance record is saved.

Prevent duplicate check-in records and invalid check-out operations.

The final attendance capture method must be confirmed with Vesta.

Possible options:

- Manual attendance by an authorized manager.
- Employee self check-in/check-out.
- GPS-based attendance.
- Biometric integration.

Do not implement GPS or biometric verification unless explicitly required.

### 7.3 Attendance Management Page

Available to authorized managers.

**Features**

- View all employees in the department.
- View daily attendance.
- View monthly attendance.
- Correct attendance records with authorization.
- Record leave information.
- Export attendance reports.

### 7.4 Attendance Dashboard

Display:

- Present today.
- Absent today.
- Employees on leave.
- Half-day attendance.
- Monthly attendance percentage.

### 7.5 Attendance History

Each employee should have a monthly attendance calendar.

Display:

- Present days.
- Absent days.
- Leave days.
- Holidays.
- Weekly offs.

Maintain historical attendance records.

# MODULE 08 – Notifications & Reminders

### Purpose

Keep users informed about assignments, deadlines and pending responsibilities.

**Task notifications**

- New task assigned.
- Task reassigned.
- Task deadline approaching.
- Task overdue.
- Task completed.
- Task sent for review.
- Task approved.
- Task rejected.
- Task reopened.

**R&R notifications**

- New responsibility assigned.
- Daily checklist available.
- Weekly checklist available.
- Monthly checklist available.
- Checklist overdue.
- Responsibility updated.

**Attendance notifications**

- Missing check-in.
- Missing check-out.
- Attendance correction.
- Leave status update.

**Management notifications**

- Department tasks overdue.
- Department checklist completion below configured threshold.
- Employee task completion delayed.

### Notification Center Page

Display:

- Notification title.
- Description.
- Date and time.
- Related module.
- Read / Unread status.
- Navigation to related record.

Support mark as read and mark all as read.

Notifications should be generated from backend events, not only from frontend interactions.

# MODULE 09 – Reports & Analytics

### Purpose

Provide management with an understanding of organizational performance.

### 9.1 Task Reports

Display:

- Total tasks.
- Completed tasks.
- Pending tasks.
- Overdue tasks.
- Department-wise completion.
- Employee-wise completion.
- Task completion trends.

### 9.2 R&R Reports

Display:

- Total assigned responsibilities.
- Completed checklists.
- Pending checklists.
- Missed checklists.
- Department compliance percentage.
- Employee-wise compliance.

### 9.3 Attendance Reports

Display:

- Daily attendance.
- Monthly attendance.
- Department-wise attendance.
- Employee-wise attendance.
- Leave summary.

### 9.4 Department Performance

Compare departments using:

- Task completion percentage.
- Overdue tasks.
- R&R compliance.
- Attendance percentage.

Provide date-range filtering.

Support CSV and Excel exports where authorized.

Reports must be calculated using actual database records.

# MODULE 10 – Application Settings

### Purpose

Allow authorized users to configure organization-wide settings.

### 10.1 General Settings

- Organization name.
- Organization logo.
- Contact information.
- Timezone.
- Date format.

Default timezone: `Asia/Kolkata`.

### 10.2 Task Settings

- Default priority.
- Default task visibility.
- Deadline reminder intervals.
- Task review configuration.
- Overdue rules.

### 10.3 R&R Settings

- Available frequencies.
- Checklist generation schedule.
- Completion cutoff.
- Reminder intervals.
- Missed checklist rules.

### 10.4 Attendance Settings

- Working hours.
- Check-in rules.
- Check-out rules.
- Attendance statuses.
- Weekly holidays.
- Leave configuration.

All business rules should be configurable wherever possible.

# MODULE 11 – Audit Logs

### Purpose

Maintain a history of important actions for organizational accountability.

Record:

- User creation.
- Role changes.
- Permission changes.
- Department updates.
- Task assignments.
- Task modifications.
- Checklist completion.
- Attendance corrections.
- R&R modifications.

Each log should contain:

- User ID.
- Action.
- Entity type.
- Entity ID.
- Timestamp.
- Previous value, where appropriate.
- New value, where appropriate.

Audit records should be protected from unauthorized modification.

## 6. Complete End-to-End Business Workflows

### Workflow 1 – Initial Organization Setup

1. Create the organization.
2. Configure the MD account.
3. Configure the GM account.
4. Create six initial departments.
5. Add department managers.
6. Add department employees.
7. Configure reporting relationships.
8. Assign application roles.
9. Configure permissions.
10. Activate employee accounts.

**Expected result:** The organization is ready for operational management.

### Workflow 2 – Task Assignment by GM

1. GM logs into VestaOne.
2. Opens the GM Dashboard.
3. Navigates to Task Management.
4. Clicks Create Task.
5. Enters task details.
6. Selects a department.
7. Selects the department manager.
8. Sets priority and deadline.
9. Selects visibility.
10. Creates the task.
11. The department manager receives a notification.
12. The task appears on the manager dashboard.

### Workflow 3 – Manager Assigns Task to Employee

Subject to the final permission policy:

1. Manager opens Team Tasks.
2. Selects an employee.
3. Creates a task.
4. Adds instructions.
5. Sets a deadline.
6. Assigns the task.
7. Employee receives a notification.
8. Employee opens the task.
9. Employee updates progress.
10. Employee completes the task.
11. Manager reviews completion, if review is enabled.
12. Task status becomes Completed.

### Workflow 4 – Daily R&R Checklist

1. Administrator or authorized manager creates an R&R template.
2. Assigns it to a department or employee.
3. Configures frequency as Daily.
4. System generates the daily checklist.
5. Employee opens My Responsibilities.
6. Views today's checklist.
7. Completes checklist items.
8. Adds remarks or proof if required.
9. System records completion.
10. Manager views department compliance.
11. GM views overall compliance.

### Workflow 5 – Weekly R&R Checklist

1. A weekly responsibility is configured.
2. The system generates the checklist on the configured weekday.
3. Assigned user completes the items during the defined period.
4. The system records completion.
5. The manager reviews the checklist.
6. Incomplete items are marked according to the configured rules.
7. The GM can view the weekly report.

### Workflow 6 – Attendance

1. Employee logs in.
2. Opens Attendance.
3. Checks in.
4. System records attendance.
5. Employee checks out.
6. System calculates working duration.
7. Manager views department attendance.
8. GM views organization-wide attendance.

### Workflow 7 – Management Monitoring

1. MD or GM logs in.
2. Opens the management dashboard.
3. Reviews department performance.
4. Identifies overdue tasks.
5. Reviews R&R compliance.
6. Checks attendance.
7. Opens specific employee or department records.
8. Takes necessary follow-up action.

## 7. Navigation & Page Structure

The sidebar should change based on the user's role and permissions.

### MD Navigation

- Dashboard
- Organization
  - Departments
  - Employees
  - Organizational Hierarchy
- Tasks
  - All Tasks
  - Create Task
  - MD Private Tasks
- R&R
  - Responsibility Templates
  - Department Responsibilities
  - R&R Monitoring
- Attendance
  - Daily Attendance
  - Monthly Attendance
- Reports
  - Task Reports
  - R&R Reports
  - Attendance Reports
  - Department Performance
- Notifications
- Settings
- Audit Logs

### GM Navigation

- Dashboard
- Departments
- Employees
- Tasks
- R&R Monitoring
- Attendance
- Reports
- Notifications

### Manager Navigation

- Dashboard
- My Tasks
- Team Tasks
- R&R Management
- My Checklist
- Team Checklist
- Attendance
- Team Members
- Department Reports
- Notifications

### Employee Navigation

- Dashboard
- My Tasks
- My Responsibilities
- My Checklist
- My Attendance
- Notifications
- My Profile

The application must hide unauthorized navigation items and independently enforce permissions on backend endpoints.

## 8. Suggested Database Structure

Use a normalized relational database.

| Table | Purpose |
|---|---|
| organizations | Organization information |
| users | Login accounts |
| employees | Employee details |
| departments | Department information |
| roles | Application roles |
| permissions | Available permissions |
| role_permissions | Role-permission mapping |
| reporting_relationships | Reporting hierarchy |
| tasks | Main task records |
| task_assignments | Task assignee mapping |
| task_checklists | Task checklist items |
| task_comments | Task comments |
| task_attachments | Task files |
| task_activity_logs | Task history |
| rr_templates | Reusable R&R templates |
| responsibilities | Assigned responsibilities |
| responsibility_items | Responsibility checklist definitions |
| checklist_instances | Generated recurring checklists |
| checklist_responses | Individual completion records |
| attendance_records | Employee attendance |
| leave_records | Leave information |
| notifications | User notifications |
| audit_logs | System audit history |
| organization_settings | Organization configuration |

### Important database considerations

- Use UUIDs or another consistent unique identifier strategy.
- Store timestamps in UTC and display them in Asia/Kolkata.
- Maintain created_at and updated_at.
- Use foreign-key relationships.
- Add indexes to frequently filtered fields.
- Use soft deletion where historical records must be preserved.
- Maintain separate records for responsibility templates and generated checklist instances.
- Prevent duplicate recurring checklist generation for the same responsibility and period.
- Preserve historical task and attendance information.

## 9. Technical Architecture & Development Guidelines

The final technology stack should be selected based on the existing repository and deployment requirements. Do not replace an existing working stack without a valid technical reason.

**Suggested architecture**

```text
Frontend
   |
Backend API
   |
Authentication & Authorization
   |
Business Logic Services
   |
Relational Database
   |
Notification / Background Job Services
```

### Frontend Requirements

- Component-based architecture.
- Reusable UI components.
- Centralized API service.
- Protected routes.
- Role-based navigation.
- Form validation.
- Consistent error handling.
- Loading and empty states.
- Responsive design.

### Backend Requirements

- Secure authentication.
- RBAC middleware.
- Organization-level data access.
- Department-level authorization.
- Task management APIs.
- R&R management APIs.
- Checklist generation services.
- Attendance APIs.
- Notification services.
- Reporting APIs.
- Audit logging.

### API Organization

Suggested API groups:

- `/api/auth`
- `/api/users`
- `/api/employees`
- `/api/departments`
- `/api/roles`
- `/api/permissions`
- `/api/tasks`
- `/api/task-checklists`
- `/api/responsibilities`
- `/api/rr-templates`
- `/api/checklists`
- `/api/attendance`
- `/api/notifications`
- `/api/reports`
- `/api/settings`
- `/api/audit-logs`

All endpoints must validate authentication, authorization and request data.

## 10. Automation Requirements

VestaOne should automate repetitive management activities.

### Automation 1 – Recurring Checklist Generation

Automatically generate daily, weekly and monthly responsibility checklists.

### Automation 2 – Task Deadline Reminders

Notify assigned users before task deadlines.

### Automation 3 – Overdue Task Identification

Automatically identify tasks that have passed their due date without completion.

### Automation 4 – Checklist Missed Status

Identify recurring checklist items that were not completed within their configured period.

### Automation 5 – Management Notifications

Notify authorized management users about overdue tasks and missed responsibilities.

### Automation 6 – Dashboard Calculations

Automatically update task counts, checklist completion percentages and attendance summaries using actual records.

### Automation 7 – Scheduled Reports

Allow management to receive daily, weekly or monthly performance summaries if this feature is approved.

Background jobs must be reliable, idempotent and safe to retry.

## 11. Security & Data Integrity

Implement the following:

- Secure password hashing.
- Authentication token/session management.
- Role-based authorization.
- Backend permission validation.
- Input validation.
- Protection against unauthorized record access.
- Secure file uploads.
- Audit trails.
- Rate limiting for sensitive endpoints.
- Environment-based secrets.
- Database backups.
- Proper error handling.

Never expose sensitive organization information through unrestricted APIs.

## 12. Development Phases

The development agent should follow these phases in sequence.

### Phase 1 – Project Foundation

- Initialize project structure.
- Configure environment variables.
- Establish database connection.
- Create base UI layout.
- Implement authentication.
- Implement protected routing.
- Configure RBAC.

**Deliverable:** Working login and role-based application foundation.

### Phase 2 – Organization Management

- Department management.
- Employee management.
- Role management.
- Permission management.
- Organizational hierarchy.

**Deliverable:** Fully configurable organization structure.

### Phase 3 – Dashboard Development

- MD dashboard.
- GM dashboard.
- Department manager dashboard.
- Employee dashboard.
- Role-based summary metrics.

**Deliverable:** Functional dashboards for all roles.

### Phase 4 – Task Management

- Create task.
- Assign task.
- Task listing.
- Task details.
- Task checklist.
- Task status updates.
- Comments and attachments.
- Task visibility.
- Activity history.

**Deliverable:** Complete task assignment and tracking workflow.

### Phase 5 – R&R Management

- R&R templates.
- Department responsibilities.
- Responsibility assignments.
- Recurring schedules.
- Checklist generation.
- Checklist completion.
- R&R monitoring.

**Deliverable:** Automated recurring responsibility management.

### Phase 6 – Attendance Management

- Check-in/check-out.
- Attendance records.
- Department attendance.
- Attendance history.
- Monthly attendance reports.

**Deliverable:** Working attendance module.

### Phase 7 – Notifications & Automation

- Task notifications.
- Deadline reminders.
- Overdue identification.
- R&R reminders.
- Checklist generation jobs.
- Management alerts.

**Deliverable:** Automated operational notifications.

### Phase 8 – Reports & Analytics

- Task reports.
- R&R reports.
- Attendance reports.
- Department performance.
- Export functionality.

**Deliverable:** Management reporting system.

### Phase 9 – Testing & Deployment

- Authentication testing.
- Role permission testing.
- Task workflow testing.
- R&R recurrence testing.
- Attendance testing.
- Security testing.
- Responsive testing.
- Production deployment.

**Deliverable:** Production-ready VestaOne application.

## 13. Testing & Acceptance Criteria

Every module must be tested before marking it complete.

### Authentication

- Users can log in with valid credentials.
- Invalid credentials are rejected.
- Inactive users cannot access the application.
- Dashboard redirects according to user role.

### Organization

- Departments can be created.
- Employees can be assigned to departments.
- Reporting relationships can be configured.
- Inactive departments and users are handled correctly.

### Task Management

- Authorized users can create tasks.
- Tasks can be assigned to authorized employees.
- Assigned employees can update progress.
- Completed tasks show correct completion timestamps.
- Overdue tasks are correctly identified.
- MD-private tasks cannot be accessed by other users.
- Task counts match the underlying task records.

### R&R

- Responsibilities can be created.
- Responsibilities can be assigned.
- Daily checklists are generated correctly.
- Weekly checklists are generated correctly.
- Monthly checklists are generated correctly.
- Previous checklist records remain available.
- Completion percentages match actual completed items.

### Attendance

- Check-in works correctly.
- Check-out works correctly.
- Duplicate attendance records are prevented.
- Attendance history is accurate.
- Monthly summaries match actual attendance records.

### Reporting

- Dashboard metrics match database records.
- Department filters work correctly.
- Date filters work correctly.
- Unauthorized users cannot view restricted reports.

## 14. Important Open Questions for Vesta

These points require confirmation from the client before finalizing the business logic.

1. **Actual R&R Documents:** Can Vesta provide the department-wise Roles & Responsibilities documents for all six departments?
2. **Task Assignment:** Can managers assign tasks to their own department employees, or can only the MD and GM assign tasks?
3. **Task Visibility:** Does "all tasks can be viewed by others except MD Task" mean all employees can view every department's tasks?
4. **MD Task Privacy:** Are only tasks assigned to the MD private, or are tasks created by the MD also private?
5. **Attendance:** Should employees check in and check out themselves, or should managers record attendance?
6. **R&R Approval:** Should completed checklists be automatically accepted or reviewed by the department manager?
7. **Recurring Checklists:** What are the exact daily, weekly and monthly responsibilities and their completion deadlines?
8. **Employee Hierarchy:** How many reporting levels exist under each department manager?
9. **Task Escalation:** Should overdue tasks automatically be escalated to the GM?
10. **Notifications:** Should the system support email, in-app notifications, WhatsApp or push notifications?
11. **Leave Management:** Should leave requests and approvals be included in the attendance module?
12. **Mobile Access:** Should employees use VestaOne through a mobile-responsive website or a separate mobile application?

These decisions should be documented before implementing the corresponding business rules.

## 15. Instructions for AI Development Agents

This section is mandatory for any AI coding agent working on VestaOne.

You are developing VestaOne, an Enterprise Operations & Workforce Management Platform for Vesta.

Treat this README as the primary business and functional reference.

### Rule 1 – Understand Before Implementing

Before writing code:

- Inspect the existing repository.
- Identify the existing framework and dependencies.
- Understand the current folder structure.
- Check whether database schemas and APIs already exist.
- Identify completed and incomplete features.
- Do not overwrite working implementations unnecessarily.

### Rule 2 – Follow the Business Hierarchy

Understand the distinction between:

- MD.
- GM.
- Department Managers / HODs.
- Employees.

Never treat all users as having identical access.

### Rule 3 – Keep Modules Independent

Each major module should have a clear separation of responsibilities.

Task Management must not be mixed with R&R management.

R&R templates must be separated from generated recurring checklists.

Attendance must maintain its own records and reporting logic.

### Rule 4 – Build Complete Features

Do not build frontend-only demonstrations for features expected to work.

For every feature:

- Implement the frontend.
- Implement the required backend API.
- Implement database operations.
- Implement permission validation.
- Add loading and error handling.
- Validate the end-to-end workflow.

### Rule 5 – Never Hardcode Business Data

Do not hardcode:

- Employees.
- Department assignments.
- R&R responsibilities.
- Task assignments.
- Attendance records.
- Dashboard metrics.

Use database-driven information.

Seed initial departments and roles only where required.

### Rule 6 – Preserve Data Privacy

The MD-private task requirement must be enforced across:

- Task listings.
- Task details.
- Search.
- Dashboard metrics.
- Reports.
- Exports.
- Notifications.

Do not rely only on frontend visibility.

### Rule 7 – Follow the Design System

Maintain consistent layouts, typography, colors, buttons, forms, tables and navigation across every module.

Do not introduce unrelated UI styles on individual pages.

### Rule 8 – Implement Automation Correctly

Recurring checklist generation and deadline reminders must run through reliable backend jobs.

Avoid generating duplicate checklist instances.

Maintain historical records.

### Rule 9 – Test Every Workflow

Test complete user journeys rather than checking only whether individual pages render.

### Rule 10 – Maintain Documentation

Update documentation whenever:

- A module is implemented.
- A database schema changes.
- An API is introduced.
- A permission rule changes.
- A workflow is modified.

### Rule 11 – Work Incrementally

Implement one module at a time.

After completing each module:

1. Review the implementation.
2. Run the application.
3. Test the user workflow.
4. Fix errors.
5. Verify permissions.
6. Update the implementation status.

Do not start multiple unfinished modules without validating their dependencies.

### Rule 12 – Report Progress

After each development phase, report:

- Completed modules.
- Completed pages.
- APIs implemented.
- Database changes.
- Testing results.
- Outstanding issues.
- Pending client clarifications.

## 16. Definition of Done

VestaOne can be considered ready for initial production release when:

- All authorized users can log in.
- Organizational hierarchy is configurable.
- All six departments are supported.
- Role-based dashboards are functional.
- Task assignment and tracking work end to end.
- MD-private task visibility is enforced.
- R&R templates and recurring checklists work correctly.
- Attendance is recorded accurately.
- Notifications work.
- Reports reflect actual database records.
- All important actions are audited.
- Application security and access permissions are tested.
- The application works on desktop, tablet and mobile.
- Deployment and environment documentation are available.

## 17. Final Product Vision

VestaOne should become the central operational management system for Vesta.

It should provide a single place where management can understand what is happening across the organization, managers can monitor their departments, and employees can understand and complete their responsibilities.

The platform should eliminate unnecessary manual follow-ups, improve transparency, establish accountability and provide management with accurate operational visibility.

**VestaOne – One Organization. One Platform. Complete Control.**
