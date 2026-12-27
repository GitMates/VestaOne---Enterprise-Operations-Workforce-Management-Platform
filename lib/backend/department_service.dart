import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/department_model.dart';
import 'supabase_client.dart';

class DepartmentService {
  Future<List<DepartmentModel>> getActiveDepartments() async {
    final data = await supabase
        .from('departments')
        .select()
        .eq('active', true)
        .order('name');

    return (data as List)
        .map((e) => DepartmentModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<DepartmentModel>> getAllDepartments() async {
    final data = await supabase
        .from('departments')
        .select()
        .order('name');

    return (data as List)
        .map((e) => DepartmentModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// The code is not shown in the UI, but the database column is required and
  /// unique, so derive one from the name.
  Future<String> _generateCode(String name) async {
    final rows = await supabase.from('departments').select('code');
    final taken = rows.map((r) => (r['code'] as String).toUpperCase()).toSet();

    final letters = name.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    final base = letters.isEmpty ? 'DEPT' : letters.substring(0, letters.length.clamp(0, 8));
    var code = base;
    for (var n = 2; taken.contains(code); n++) {
      code = '$base$n';
    }
    return code;
  }

  Future<DepartmentModel> createDepartment({
    required String name,
    required String description,
  }) async {
    final row = await supabase.from('departments').insert({
      'code': await _generateCode(name),
      'name': name,
      'description': description,
    }).select().single();

    return DepartmentModel.fromJson(row);
  }

  Future<void> updateDepartment(String id, Map<String, dynamic> updates) async {
    await supabase.from('departments').update(updates).eq('id', id);
  }

  Future<void> toggleActive(String id, bool active) async {
    await supabase.from('departments').update({'active': active}).eq('id', id);
  }

  /// Counts the records that still refer to a department. Members are linked by
  /// department id; tasks and queries store the department name.
  Future<({int members, int tasks, int queries})> getDependencies(DepartmentModel dept) async {
    final counts = await Future.wait([
      supabase.from('profiles').count(CountOption.exact).eq('department_id', dept.id),
      supabase.from('tasks').count(CountOption.exact).eq('department', dept.name),
      supabase
          .from('tasks')
          .count(CountOption.exact)
          .eq('depends_on_department', dept.name)
          .neq('department', dept.name),
      supabase.from('queries').count(CountOption.exact).eq('assigned_to_department', dept.name),
    ]);
    return (members: counts[0], tasks: counts[1] + counts[2], queries: counts[3]);
  }

  Future<void> deleteDepartment(String id) async {
    // RLS filters out rows the user may not delete without raising an error,
    // so confirm that a row was actually removed.
    final deleted = await supabase.from('departments').delete().eq('id', id).select('id');
    if (deleted.isEmpty) {
      throw Exception('Department was not deleted. Only the Managing Director can delete departments.');
    }
  }
}
