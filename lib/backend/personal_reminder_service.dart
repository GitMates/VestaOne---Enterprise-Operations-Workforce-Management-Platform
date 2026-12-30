import '../models/personal_reminder_model.dart';
import 'supabase_client.dart';

/// The MD's Personal Tasks, Clients and Follow Ups lists. Who may do what is
/// enforced in the database (migration_personal_reminders.sql).
class PersonalReminderService {
  Future<List<PersonalReminderModel>> getByCategory(String category) async {
    final data = await supabase.from('personal_reminders').select().eq('category', category).order('created_at');
    return (data as List).map((e) => PersonalReminderModel.fromJson(e as Map<String, dynamic>)).toList();
  }

  Future<Map<String, int>> getPendingCounts() async {
    final rows = await supabase.from('personal_reminders').select('category').eq('status', 'pending');
    final counts = <String, int>{};
    for (final row in rows) {
      final category = row['category'] as String;
      counts[category] = (counts[category] ?? 0) + 1;
    }
    return counts;
  }

  Future<void> create({required String category, required String particulars, required String remarks, DateTime? dueDate}) async {
    await supabase.from('personal_reminders').insert({
      'category': category,
      'particulars': particulars,
      'remarks': remarks,
      'due_date': _date(dueDate),
      'created_by': supabase.auth.currentUser!.id,
    });
  }

  Future<void> update(String id, {required String particulars, required String remarks, DateTime? dueDate}) async {
    // .single() makes it an error when the entry was already done or removed
    await supabase
        .from('personal_reminders')
        .update({'particulars': particulars, 'remarks': remarks, 'due_date': _date(dueDate)})
        .eq('id', id)
        .select('id')
        .single();
  }

  String? _date(DateTime? d) => d?.toIso8601String().split('T').first;

  Future<void> delete(String id) async {
    await supabase.from('personal_reminders').delete().eq('id', id).select('id').single();
  }

  Future<void> setDone(String id, bool done) async {
    await supabase.rpc('set_personal_reminder_done', params: {'p_id': id, 'p_done': done});
  }
}
