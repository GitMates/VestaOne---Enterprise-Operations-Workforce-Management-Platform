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

  Future<DepartmentModel> createDepartment({
    required String code,
    required String name,
    required String description,
  }) async {
    final row = await supabase.from('departments').insert({
      'code': code,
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
}
