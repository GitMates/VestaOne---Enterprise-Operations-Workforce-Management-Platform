import '../models/finance_reminder_model.dart';
import 'supabase_client.dart';

/// Finance reminders the GM creates for the MD. Who may do what is enforced
/// in the database (migration_finance_reminders.sql).
class FinanceService {
  Future<List<FinanceReminderModel>> getAll() async {
    final data = await supabase.from('finance_reminders').select().order('created_at');
    return (data as List).map((e) => FinanceReminderModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<int> getPendingCount() => supabase.from('finance_reminders').count().eq('status', 'pending');

  Future<void> create({required String head, required String title, double? amount, DateTime? dueDate}) async {
    final md = await supabase
        .from('profiles')
        .select('id')
        .eq('role_id', 'md')
        .eq('status', 'active')
        .order('created_at')
        .limit(1)
        .maybeSingle();
    if (md == null) throw Exception('No active Managing Director to assign this to');
    await supabase.from('finance_reminders').insert({
      ..._fields(head, title, amount, dueDate),
      'created_by': supabase.auth.currentUser!.id,
      'assigned_to': md['id'],
    });
  }

  Future<void> update(String id, {required String head, required String title, double? amount, DateTime? dueDate}) async {
    // .single() makes it an error when the entry was already done or removed
    await supabase.from('finance_reminders').update(_fields(head, title, amount, dueDate)).eq('id', id).select('id').single();
  }

  Future<void> delete(String id) async {
    await supabase.from('finance_reminders').delete().eq('id', id).select('id').single();
  }

  Future<void> setDone(String id, bool done) async {
    await supabase.rpc('set_finance_reminder_done', params: {'p_id': id, 'p_done': done});
  }

  Map<String, dynamic> _fields(String head, String title, double? amount, DateTime? dueDate) => {
        'head': head,
        'title': title,
        'amount': amount,
        'due_date': dueDate?.toIso8601String().split('T').first,
      };
}
