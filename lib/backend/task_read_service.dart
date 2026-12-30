import 'supabase_client.dart';

class TaskReadService {
  Future<void> markTaskRead(String taskId) async {
    await supabase.from('tasks').update({'is_read': true}).eq('id', taskId);
  }

  Future<Map<String, int>> getUnreadCountsByDepartment() async {
    final rows = await supabase
        .from('tasks')
        .select('department')
        .eq('is_read', false)
        .isFilter('verified_at', null);
    final counts = <String, int>{};
    for (final row in rows) {
      final dept = row['department'] as String;
      counts[dept] = (counts[dept] ?? 0) + 1;
    }
    return counts;
  }
}
