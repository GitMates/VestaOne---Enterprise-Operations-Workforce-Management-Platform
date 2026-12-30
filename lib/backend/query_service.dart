import '../models/query_model.dart';
import 'supabase_client.dart';

class QueryService {
  static const _selectWithJoins =
      '*, raiser:profiles!queries_raised_by_fkey(full_name), assignee:profiles!queries_assigned_to_user_fkey(full_name), task:tasks!queries_task_id_fkey(title, task_code, description, department, assigned_to)';

  Future<String> _generateQueryCode() async {
    final result = await supabase.rpc('generate_query_code');
    return result as String;
  }

  Future<QueryModel> createQuery({
    required String taskId,
    required String raisedBy,
    String? assignedToUser,
    String? assignedToDepartment,
    required String reason,
  }) async {
    final queryCode = await _generateQueryCode();

    final row = await supabase.from('queries').insert({
      'query_code': queryCode,
      'task_id': taskId,
      'raised_by': raisedBy,
      'assigned_to_user': assignedToUser,
      'assigned_to_department': assignedToDepartment,
      'reason': reason,
      'status': 'open',
    }).select(_selectWithJoins).single();

    return QueryModel.fromJson(row);
  }

  Future<List<QueryModel>> getQueriesForTask(String taskId) async {
    final data = await supabase
        .from('queries')
        .select(_selectWithJoins)
        .eq('task_id', taskId)
        .order('created_at', ascending: false);

    return (data as List)
        .map((e) => QueryModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<QueryModel>> getOpenQueries() async {
    final data = await supabase
        .from('queries')
        .select(_selectWithJoins)
        .eq('status', 'open')
        .order('created_at', ascending: false);

    return (data as List)
        .map((e) => QueryModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<QueryModel>> getQueriesAssignedToUser(String userId) async {
    final data = await supabase
        .from('queries')
        .select(_selectWithJoins)
        .eq('assigned_to_user', userId)
        .order('created_at', ascending: false);

    return (data as List)
        .map((e) => QueryModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<QueryModel>> getQueriesRaisedByUser(String userId) async {
    final data = await supabase
        .from('queries')
        .select(_selectWithJoins)
        .eq('raised_by', userId)
        .order('created_at', ascending: false);

    return (data as List)
        .map((e) => QueryModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// All open queries plus those answered in the last 14 days.
  Future<List<QueryModel>> getRecentQueries() async {
    final since = DateTime.now().toUtc().subtract(const Duration(days: 14)).toIso8601String();
    final data = await supabase
        .from('queries')
        .select(_selectWithJoins)
        .or('status.eq.open,resolved_at.gte.$since')
        .order('created_at', ascending: false);

    return (data as List)
        .map((e) => QueryModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Answers a query (who may do so is enforced in the database).
  Future<void> resolveQuery(String queryId, String resolution) async {
    await supabase.rpc('resolve_query', params: {'p_query_id': queryId, 'p_resolution': resolution});
  }

  Future<void> escalateQuery(String queryId) async {
    await supabase
        .from('queries')
        .update({'status': 'escalated'})
        .eq('id', queryId);
  }

  /// Count of open queries per department (for dashboard depends column)
  Future<Map<String, DeptQueryInfo>> getOpenQueryStatsByDepartment() async {
    final data = await supabase
        .from('queries')
        .select('task_id, assigned_to_department, assigned_to_user, reason, task:tasks!queries_task_id_fkey(department, status), assignee:profiles!queries_assigned_to_user_fkey(full_name)')
        .eq('status', 'open');

    final rows = data as List;
    final Map<String, DeptQueryInfo> result = {};

    for (final row in rows) {
      final task = row['task'] as Map<String, dynamic>?;
      final dept = task?['department'] as String?;
      if (dept == null) continue;
      final taskStatus = task?['status'] as String?;
      if (taskStatus == 'completed') continue;

      final depDept = row['assigned_to_department'] as String? ?? '';
      final assignee = row['assignee'] as Map<String, dynamic>?;
      final assigneeName = assignee?['full_name'] as String? ?? '';
      final reason = row['reason'] as String? ?? '';

      final depends = depDept.isNotEmpty
          ? (assigneeName.isNotEmpty ? '$depDept ($assigneeName)' : depDept)
          : assigneeName;

      result[dept] = DeptQueryInfo(depends: depends, reason: reason);
    }

    return result;
  }
}

class DeptQueryInfo {
  final String depends;
  final String reason;
  DeptQueryInfo({required this.depends, required this.reason});
}
