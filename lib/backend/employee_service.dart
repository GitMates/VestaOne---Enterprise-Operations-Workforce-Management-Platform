import '../models/employee_model.dart';
import 'supabase_client.dart';

class EmployeeService {
  Future<List<EmployeeModel>> getAllEmployees() async {
    final data =
        await supabase.from('profiles').select().order('created_at');

    return (data as List)
        .map((e) => EmployeeModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<EmployeeModel>> getPendingEmployees() async {
    final data = await supabase
        .from('profiles')
        .select()
        .eq('status', 'pending')
        .order('created_at');

    return (data as List)
        .map((e) => EmployeeModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> activateEmployee(String id) async {
    await supabase
        .from('profiles')
        .update({'status': 'active'}).eq('id', id);
  }

  Future<void> deactivateEmployee(String id) async {
    await supabase
        .from('profiles')
        .update({'status': 'inactive'}).eq('id', id);
  }

  Future<void> removeEmployee(String id) async {
    await supabase.from('profiles').delete().eq('id', id);
  }

  Future<void> updateEmployee(
    String id,
    Map<String, dynamic> updates,
  ) async {
    await supabase.from('profiles').update(updates).eq('id', id);
  }

  Future<EmployeeModel?> getMdUser() async {
    final data = await supabase
        .from('profiles')
        .select()
        .eq('role_id', 'md')
        .eq('status', 'active')
        .maybeSingle();
    if (data == null) return null;
    return EmployeeModel.fromJson(data);
  }
}
