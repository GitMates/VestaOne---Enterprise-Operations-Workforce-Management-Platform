import '../models/reminder_model.dart';
import 'supabase_client.dart';

class ReminderService {
  static const _selectWithJoins =
      '*, creator:profiles!reminders_created_by_fkey(full_name), assignee:profiles!reminders_assigned_to_fkey(full_name)';

  Future<List<ReminderModel>> getRemindersForUser(String userId) async {
    final data = await supabase
        .from('reminders')
        .select(_selectWithJoins)
        .eq('assigned_to', userId)
        .neq('status', 'dismissed')
        .order('due_date');

    final reminders = (data as List)
        .map((e) => ReminderModel.fromJson(e as Map<String, dynamic>))
        .toList();
    return _processLifecycle(reminders);
  }

  Future<List<ReminderModel>> getRemindersCreatedBy(String userId) async {
    final data = await supabase
        .from('reminders')
        .select(_selectWithJoins)
        .eq('created_by', userId)
        .order('due_date');

    final reminders = (data as List)
        .map((e) => ReminderModel.fromJson(e as Map<String, dynamic>))
        .toList();
    return _processLifecycle(reminders);
  }

  /// Automatically moves past-due pending reminders to completed and deletes
  /// completed reminders after 1 day.
  Future<List<ReminderModel>> _processLifecycle(List<ReminderModel> reminders) async {
    final now = DateTime.now();
    final result = <ReminderModel>[];

    for (final r in reminders) {
      if (r.isPending && r.daysRemaining < 0) {
        try {
          await markCompleted(r.id);
        } catch (_) {}
        final completed = r.copyWith(status: 'completed', completedAt: now);
        if (!completed.isExpiredCompleted) {
          result.add(completed);
        }
      } else if (r.isCompleted && r.isExpiredCompleted) {
        try {
          await deleteReminder(r.id);
        } catch (_) {}
      } else {
        result.add(r);
      }
    }

    return result;
  }

  Future<ReminderModel> createReminder({
    required String title,
    String? description,
    required DateTime dueDate,
    required String priority,
    required String createdBy,
    required String assignedTo,
  }) async {
    final row = await supabase.from('reminders').insert({
      'title': title,
      'description': description,
      'due_date': dueDate.toIso8601String().split('T').first,
      'priority': priority,
      'created_by': createdBy,
      'assigned_to': assignedTo,
    }).select(_selectWithJoins).single();
    return ReminderModel.fromJson(row);
  }

  Future<void> markCompleted(String reminderId) async {
    await supabase.from('reminders').update({
      'status': 'completed',
      'completed_at': DateTime.now().toIso8601String(),
    }).eq('id', reminderId);
  }

  Future<void> markDismissed(String reminderId) async {
    await supabase.from('reminders').update({
      'status': 'dismissed',
    }).eq('id', reminderId);
  }

  Future<void> updateReminder(String reminderId, {
    String? title,
    String? description,
    DateTime? dueDate,
    String? priority,
  }) async {
    final updates = <String, dynamic>{};
    if (title != null) updates['title'] = title;
    if (description != null) updates['description'] = description;
    if (dueDate != null) updates['due_date'] = dueDate.toIso8601String().split('T').first;
    if (priority != null) updates['priority'] = priority;

    if (updates.isNotEmpty) {
      await supabase.from('reminders').update(updates).eq('id', reminderId);
    }
  }

  Future<void> deleteReminder(String reminderId) async {
    await supabase.from('reminders').delete().eq('id', reminderId);
  }
}
