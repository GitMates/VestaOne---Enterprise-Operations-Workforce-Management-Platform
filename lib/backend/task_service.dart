import 'dart:convert';

import '../models/task_model.dart';
import 'supabase_client.dart';

class TaskService {
  static const _selectWithJoins =
      '*, assignee:profiles!tasks_assigned_to_fkey(full_name, department_id), creator:profiles!tasks_assigned_by_fkey(full_name)';

  Future<String> _generateTaskCode() async {
    final result = await supabase.rpc('generate_task_code');
    return result as String;
  }

  Future<TaskModel> createTask({
    required String title,
    String? description,
    required String department,
    String? assignedTo,
    required String assignedBy,
    required String priority,
    required String visibility,
    required DateTime startDate,
    required DateTime dueDate,
    String? projectReference,
    String? remarks,
    List<String> checklist = const [],
  }) async {
    final taskCode = await _generateTaskCode();

    final row = await supabase.from('tasks').insert({
      'task_code': taskCode,
      'title': title,
      'description': description,
      'department': department,
      'assigned_to': assignedTo,
      'assigned_by': assignedBy,
      'priority': priority,
      'visibility': visibility,
      'status': 'pending',
      'start_date': startDate.toIso8601String().split('T').first,
      'due_date': dueDate.toIso8601String().split('T').first,
      'project_reference': projectReference,
      'remarks': remarks,
      'checklist': jsonEncode(checklist),
    }).select(_selectWithJoins).single();

    return TaskModel.fromJson(row);
  }

  Future<List<TaskModel>> getAllTasks() async {
    final data = await supabase
        .from('tasks')
        .select(_selectWithJoins)
        .order('created_at', ascending: false);

    return (data as List)
        .map((e) => TaskModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Tasks assigned to or created by the user, plus those of their [department].
  Future<List<TaskModel>> getTasksForUser(String userId, {String? department}) async {
    final deptFilter = department == null
        ? ''
        : ',and(department.eq."${department.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}",visibility.neq.md_private)';
    final data = await supabase
        .from('tasks')
        .select(_selectWithJoins)
        .or('assigned_to.eq.$userId,assigned_by.eq.$userId$deptFilter')
        .order('created_at', ascending: false);

    return (data as List)
        .map((e) => TaskModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<TaskModel>> getTasksByDepartment(String department) async {
    final data = await supabase
        .from('tasks')
        .select(_selectWithJoins)
        .eq('department', department)
        .order('created_at', ascending: false);

    return (data as List)
        .map((e) => TaskModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<TaskModel?> getTaskById(String taskId) async {
    final data = await supabase
        .from('tasks')
        .select(_selectWithJoins)
        .eq('id', taskId)
        .maybeSingle();
    if (data == null) return null;
    return TaskModel.fromJson(data);
  }

  Future<void> updateTaskStatus(String taskId, String status) async {
    await supabase.rpc('update_task_progress', params: {'p_task_id': taskId, 'p_status': status});
  }

  /// Moves a completed task to the Completed bucket. MD/GM only (enforced in the database).
  Future<void> verifyTask(String taskId) async {
    await supabase.rpc('verify_task', params: {'p_task_id': taskId});
  }

  /// Sends a completed task back to In Progress. MD/GM only (enforced in the database).
  Future<void> reopenTask(String taskId, String reason) async {
    await supabase.rpc('reopen_task', params: {'p_task_id': taskId, 'p_reason': reason});
  }

  Future<void> updateChecklist(String taskId, List<String> checklist) async {
    await supabase.rpc('update_task_progress', params: {'p_task_id': taskId, 'p_checklist': checklist});
  }

  Future<List<TaskModel>> getTasksAssignedTo(String userId) async {
    final data = await supabase
        .from('tasks')
        .select(_selectWithJoins)
        .eq('assigned_to', userId)
        .order('created_at', ascending: false);
    return (data as List)
        .map((e) => TaskModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> deleteTask(String taskId) async {
    await supabase.from('tasks').delete().eq('id', taskId);
  }

  /// Dashboard summary: counts for MD executive cards
  /// Finance card = critical-priority tasks from Finance department
  /// Other cards = MD's own priority categories (self-assigned or assigned-to-MD)
  Future<Map<String, int>> getDashboardCounts(String userId) async {
    final results = await Future.wait([
      supabase
          .from('tasks')
          .select('priority, status')
          .eq('assigned_to', userId),
      supabase
          .from('tasks')
          .select('id')
          .eq('department', 'Finance & Accounts')
          .eq('priority', 'critical'),
    ]);

    final userTasks = results[0] as List;
    final financeCritical = results[1] as List;

    int meetings = 0, personalTasks = 0, clients = 0, followUps = 0;

    for (final row in userTasks) {
      final p = row['priority'] as String;
      switch (p) {
        case 'meetings_appointments':
          meetings++;
          break;
        case 'personal_task':
          personalTasks++;
          break;
        case 'clients':
          clients++;
          break;
        case 'follow_ups':
          followUps++;
          break;
      }
    }

    return {
      'finance_critical': financeCritical.length,
      'meetings': meetings,
      'personal_tasks': personalTasks,
      'clients': clients,
      'follow_ups': followUps,
      'total': userTasks.length,
    };
  }

  /// Department performance matrix data (includes MD & GM rows + all departments)
  /// With [verified], counts only the Completed bucket; otherwise everything else.
  Future<List<Map<String, dynamic>>> getDepartmentStats({bool verified = false}) async {
    final results = await Future.wait([
      supabase.from('tasks').select(
          'department, status, verified_at, assigned_to, depends_on_department, depends_on_user, depend_reason, due_date, assignee:profiles!tasks_assigned_to_fkey(full_name, department_id, role_id)'),
      supabase
          .from('profiles')
          .select('id, full_name, department_id, role_id')
          .inFilter('role_id', ['md', 'gm', 'hod'])
          .eq('status', 'active'),
      supabase
          .from('departments')
          .select('name, active')
          .order('name'),
    ]);

    final rows = results[0] as List;
    final execProfiles = results[1] as List;
    final allDepts = results[2] as List;

    // Build HOD map (department_id → name) and executive name map (role → name)
    final hodMap = <String, String>{};
    String mdName = '—';
    String gmName = '—';
    String? mdId;
    String? gmId;

    for (final p in execProfiles) {
      final role = p['role_id'] as String;
      if (role == 'hod') {
        final deptId = p['department_id'] as String?;
        if (deptId != null) hodMap[deptId] = p['full_name'] as String;
      } else if (role == 'md') {
        mdName = p['full_name'] as String;
        mdId = p['id'] as String;
      } else if (role == 'gm') {
        gmName = p['full_name'] as String;
        gmId = p['id'] as String;
      }
    }

    // Pre-seed all active departments so they show even with 0 tasks
    final Map<String, _DeptAgg> deptMap = {};
    final inactiveDepts = <String>{};
    for (final d in allDepts) {
      if (d['active'] == false) {
        inactiveDepts.add(d['name'] as String);
      } else {
        deptMap[d['name'] as String] = _DeptAgg();
      }
    }

    final mdAgg = _DeptAgg();
    final gmAgg = _DeptAgg();

    for (final row in rows) {
      if ((row['verified_at'] != null) != verified) continue;
      final dept = row['department'] as String;
      final assignedTo = row['assigned_to'] as String?;
      final status = row['status'] as String;
      final dueStr = row['due_date'] as String?;

      // Aggregate into MD/GM row only when the task's department is MD/GM
      _DeptAgg? execAgg;
      if (dept == 'Managing Director') {
        execAgg = mdAgg;
      } else if (dept == 'General Manager') {
        execAgg = gmAgg;
      }

      if (execAgg != null) {
        execAgg.total++;
        if (status == 'completed') {
          execAgg.completed++;
        } else if (status == 'pending' || status == 'in_progress') {
          execAgg.pending++;
        }
        if (dueStr != null && status != 'completed') {
          final due = DateTime.parse(dueStr);
          final endOfDue = DateTime(due.year, due.month, due.day, 23, 59, 59);
          if (endOfDue.isBefore(DateTime.now())) execAgg.overdue++;
        }
        if (status != 'completed' && row['depends_on_department'] != null) {
          execAgg.depends = row['depends_on_department'] as String;
          execAgg.dependReason = row['depend_reason'] as String? ?? '';
        }
      }

      // Existing tasks must not bring a deactivated department back into the matrix
      if (inactiveDepts.contains(dept)) continue;

      // Always aggregate into the department row too
      final agg = deptMap.putIfAbsent(dept, () => _DeptAgg());
      agg.total++;
      if (status == 'completed') {
        agg.completed++;
      } else if (status == 'pending' || status == 'in_progress') {
        agg.pending++;
      }
      if (dueStr != null && status != 'completed') {
        final due = DateTime.parse(dueStr);
        final endOfDue = DateTime(due.year, due.month, due.day, 23, 59, 59);
        if (endOfDue.isBefore(DateTime.now())) agg.overdue++;
      }
      if (status != 'completed' && row['depends_on_department'] != null) {
        agg.depends = row['depends_on_department'] as String;
        agg.dependReason = row['depend_reason'] as String? ?? '';
      }
    }

    final result = <Map<String, dynamic>>[];

    // MD row first
    result.add({
      'department': 'Managing Director',
      'hod': mdName,
      'userId': mdId,
      'total': mdAgg.total,
      'completed': mdAgg.completed,
      'pending': mdAgg.pending,
      'overdue': mdAgg.overdue,
      'depends': mdAgg.depends ?? '—',
      'depend_reason': mdAgg.dependReason ?? '—',
      'isExecutive': true,
    });

    // GM row second
    result.add({
      'department': 'General Manager',
      'hod': gmName,
      'userId': gmId,
      'total': gmAgg.total,
      'completed': gmAgg.completed,
      'pending': gmAgg.pending,
      'overdue': gmAgg.overdue,
      'depends': gmAgg.depends ?? '—',
      'depend_reason': gmAgg.dependReason ?? '—',
      'isExecutive': true,
    });

    // Department rows (skip MD/GM since they have dedicated executive rows above)
    result.addAll(deptMap.entries
        .where((e) => e.key != 'Managing Director' && e.key != 'General Manager')
        .map((e) {
      return {
        'department': e.key,
        'hod': hodMap[e.key] ?? '—',
        'total': e.value.total,
        'completed': e.value.completed,
        'pending': e.value.pending,
        'overdue': e.value.overdue,
        'depends': e.value.depends ?? '—',
        'depend_reason': e.value.dependReason ?? '—',
        'isExecutive': false,
      };
    }));

    return result;
  }

  /// Fetch tasks for a specific dashboard card category
  Future<List<TaskModel>> getTasksForCard(String cardType, String userId) async {
    switch (cardType) {
      case 'finance_critical':
        final data = await supabase
            .from('tasks')
            .select(_selectWithJoins)
            .eq('department', 'Finance & Accounts')
            .eq('priority', 'critical')
            .order('created_at', ascending: false);
        return (data as List).map((e) => TaskModel.fromJson(e as Map<String, dynamic>)).toList();

      case 'meetings':
        final data = await supabase
            .from('tasks')
            .select(_selectWithJoins)
            .eq('assigned_to', userId)
            .eq('priority', 'meetings_appointments')
            .order('created_at', ascending: false);
        return (data as List).map((e) => TaskModel.fromJson(e as Map<String, dynamic>)).toList();

      case 'personal_tasks':
        final data = await supabase
            .from('tasks')
            .select(_selectWithJoins)
            .eq('assigned_to', userId)
            .eq('priority', 'personal_task')
            .order('created_at', ascending: false);
        return (data as List).map((e) => TaskModel.fromJson(e as Map<String, dynamic>)).toList();

      case 'clients':
        final data = await supabase
            .from('tasks')
            .select(_selectWithJoins)
            .eq('assigned_to', userId)
            .eq('priority', 'clients')
            .order('created_at', ascending: false);
        return (data as List).map((e) => TaskModel.fromJson(e as Map<String, dynamic>)).toList();

      case 'follow_ups':
        final data = await supabase
            .from('tasks')
            .select(_selectWithJoins)
            .eq('assigned_to', userId)
            .eq('priority', 'follow_ups')
            .order('created_at', ascending: false);
        return (data as List).map((e) => TaskModel.fromJson(e as Map<String, dynamic>)).toList();

      default:
        return [];
    }
  }
}

class _DeptAgg {
  int total = 0;
  int completed = 0;
  int pending = 0;
  int overdue = 0;
  String? depends;
  String? dependReason;
}
