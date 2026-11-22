# VestaOne — Enterprise Operations & Workforce Management Platform

> Built with **Flutter Web + Supabase PostgreSQL** · MVC Architecture

---

## Org Hierarchy

```
Managing Director (MD)
  └── General Manager (GM)
        └── Head of Department (HOD)  ×  N departments
              └── Employee  ×  N per department
```

- **MD** account is seeded directly in the database — no signup flow.
- Only **Employee / HOD / GM** can sign up. Every signup lands in `status: pending` until MD activates the account.
- Nobody can use the app without activation.

---

## Task Assignment Rules

| Logged-in Role | Can Assign Tasks To                | Notes |
|----------------|------------------------------------|-------|
| **MD**         | Self + everyone (GM, all HODs, all Employees) | Full control |
| **GM**         | MD + everyone (all HODs, all Employees)       | Cannot **view** MD's Personal Task / Clients / Follow Ups. **Can** assign Meetings & Appointments to MD. |
| **HOD**        | Self only                          | Cannot assign to other HODs, GM, or MD. Can create tasks for themselves within their department. |
| **Employee**   | Self only                          | Cannot assign to anyone else. |

### Key Principle
HODs and Employees **cannot** create tasks for others — but they **can** make their own task **dependent** on another team/person via the **Query** system (see below).

---

## Priority / Category System

| Priority           | Who Can Use It                                   | Condition |
|--------------------|--------------------------------------------------|-----------|
| Low                | All roles                                        | — |
| Medium             | All roles                                        | — |
| High               | All roles                                        | — |
| Critical           | All roles                                        | — |
| Meetings & Appointments | **MD** (self-assign) or **GM** (assign to MD only) | Cannot be assigned to HODs or Employees |
| Personal Task      | **MD only** (self-assign only)                   | — |
| Clients            | **MD only** (self-assign only)                   | — |
| Follow Ups         | **MD only** (self-assign only)                   | — |

**GM restriction**: When GM assigns to MD, the available categories are `Low / Medium / High / Critical / Meetings & Appointments` — not Personal Task, Clients, or Follow Ups.

---

## Department Dropdown (Task Creation)

| Logged-in Role | Dropdown Shows |
|----------------|---------------|
| **MD / GM**    | `Managing Director`, `General Manager` (at top, separated) + all DB departments + "+ Add Department" |
| **HOD**        | All DB departments only |
| **Employee**   | All DB departments only |

---

## Query System (Dependency Tracking)

**A Query is NOT a task assignment.** It is a dependency or clarification request raised against an existing task.

### How It Works

1. MD assigns a task to Finance HOD → Finance now has the task.
2. Finance HOD discovers the task needs clarification from CRM team.
3. Finance HOD **raises a Query** on that task, selecting CRM department and writing a reason.
4. On the MD Executive Dashboard, that task now shows:
   - **Pending** — yes (the task is blocked)
   - **Depends** — CRM (HOD Name)
   - **Reason** — "Waiting for CRM client billing confirmation"

### Self-Delay (No Query)

If a task exceeds its due date **without** any query raised, it means the delay is the assignee's own responsibility:
- **Overdue** column increments.
- **Depends** stays `—` (no external dependency).
- This tells MD the person is behind on their own work, not blocked by another team.

### Query Fields

| Field              | Description |
|--------------------|-------------|
| `task_id`          | The task this query is raised against |
| `raised_by`        | User who raised the query |
| `assigned_to_user` | Specific person the query is directed to (optional) |
| `assigned_to_department` | Department the query is directed to (optional) |
| `reason`           | Why the dependency exists / what needs clarification |
| `status`           | `open` → `resolved` |
| `created_at`       | When the query was raised |
| `resolved_at`      | When it was resolved |

### Who Can Raise Queries

| Role         | Can Raise Query Mentioning |
|--------------|---------------------------|
| **HOD**      | Other HODs, MD, GM (with reason) |
| **Employee** | Own HOD, other HODs, MD, GM (with reason) |
| **GM**       | MD, HODs (with reason) |
| **MD**       | Anyone (with reason) |

---

## MD Executive Dashboard — Summary Cards

The five top-level cards on the MD dashboard have specific data sources:

| Card                     | Data Source |
|--------------------------|------------|
| **Finance**              | Count of tasks in **Finance department** with priority = `critical`. Shows high-priority finance alerts, not a static number. |
| **Meetings & Appointments** | Count of `meetings_appointments` tasks — only MD self-assigned or GM-assigned-to-MD. |
| **Personal Tasks**       | Count of `personal_task` priority tasks — MD self-assigned only. |
| **Clients**              | Count of `clients` priority tasks — MD self-assigned only. |
| **Follow Ups**           | Count of `follow_ups` priority tasks — MD self-assigned only. |

> **Other roles** do NOT see the same cards. GM/HOD/Employee dashboards show different summaries relevant to their scope.

---

## Department Performance Matrix (Table)

Visible to MD, GM, and HOD. Rows include:

| Row Type               | Shows |
|------------------------|-------|
| **Managing Director**  | Tasks assigned to MD — total, completed, pending, depends, reason, overdue |
| **General Manager**    | Tasks assigned to GM — total, completed, pending, depends, reason, overdue |
| **HR & Admin**         | Department-level aggregation |
| **Finance & Accounts** | Department-level aggregation |
| **Technical**          | Department-level aggregation |
| **...other departments** | Department-level aggregation |

### Column Definitions

| Column      | Meaning |
|-------------|---------|
| Department / Role | Department name or executive role |
| Head / Lead | HOD name (for departments) or executive's name (for MD/GM row) |
| Total       | All tasks in this department/role |
| Completed   | Tasks with status `completed` |
| Pending     | Tasks with status `pending` or `in_progress` |
| Depends     | Department/person this row's tasks depend on (from active queries) |
| Reason      | Why the dependency exists |
| Overdue     | Tasks past due date that are NOT completed |

---

## Task vs Query — Summary

| Aspect      | Task | Query |
|-------------|------|-------|
| **What**    | A work assignment | A dependency/clarification request on an existing task |
| **Created by** | MD (anyone), GM (anyone), HOD (self), Employee (self) | Anyone who holds a task |
| **Assigned to** | A person | A person or department |
| **Effect**  | Creates new work | Marks existing task as blocked/dependent |
| **Dashboard** | Shows in total/completed/pending/overdue | Shows in depends/reason columns |

---

## Tech Stack

- **Frontend**: Flutter Web (3.32.4 / Dart 3.8.1)
- **Backend**: Supabase PostgreSQL with RLS
- **Auth**: Supabase email/password (no OAuth)
- **Architecture**: MVC with separate `/backend` service layer
- **State**: ChangeNotifier + ListenableBuilder

## Supabase Tables

| Table          | Purpose |
|----------------|---------|
| `profiles`     | User accounts — id, employee_code, full_name, email, role_id, department_id, status |
| `tasks`        | Task assignments — task_code, title, department, assigned_to/by, priority, status, dates |
| `departments`  | Organizational departments — code, name, description, head_employee_id |
| `queries`      | Dependency/clarification requests — task_id, raised_by, assigned_to, reason, status |
| `org_settings` | Organization config — secret code, etc. |
