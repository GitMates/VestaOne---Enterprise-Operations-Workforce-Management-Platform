import '../models/attendance_model.dart';
import 'supabase_client.dart';

class AttendanceService {
  static const _selectWithJoins =
      '*, user:profiles!attendance_user_id_fkey(full_name, department_id, employee_code), approver:profiles!attendance_approved_by_fkey(full_name)';

  Future<AttendanceModel?> getTodayRecord(String userId) async {
    final today = DateTime.now().toIso8601String().split('T').first;
    final data = await supabase
        .from('attendance')
        .select(_selectWithJoins)
        .eq('user_id', userId)
        .eq('date', today)
        .maybeSingle();

    if (data == null) return null;
    return AttendanceModel.fromJson(data);
  }

  Future<AttendanceModel> checkIn(String userId) async {
    final today = DateTime.now().toIso8601String().split('T').first;
    final row = await supabase.from('attendance').insert({
      'user_id': userId,
      'date': today,
      'check_in': DateTime.now().toIso8601String(),
      'status': 'present',
    }).select(_selectWithJoins).single();
    return AttendanceModel.fromJson(row);
  }

  Future<void> checkOut(String attendanceId) async {
    await supabase.from('attendance').update({
      'check_out': DateTime.now().toIso8601String(),
    }).eq('id', attendanceId);
  }

  Future<List<AttendanceModel>> getAttendanceForDate(DateTime date) async {
    final dateStr = date.toIso8601String().split('T').first;
    final data = await supabase
        .from('attendance')
        .select(_selectWithJoins)
        .eq('date', dateStr)
        .order('created_at', ascending: true);

    return (data as List)
        .map((e) => AttendanceModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<AttendanceModel>> getUserAttendanceForMonth(String userId, int year, int month) async {
    final start = '$year-${month.toString().padLeft(2, '0')}-01';
    final lastDay = DateTime(year, month + 1, 0).day;
    final end = '$year-${month.toString().padLeft(2, '0')}-${lastDay.toString().padLeft(2, '0')}';

    final data = await supabase
        .from('attendance')
        .select(_selectWithJoins)
        .eq('user_id', userId)
        .gte('date', start)
        .lte('date', end)
        .order('date');

    return (data as List)
        .map((e) => AttendanceModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<AttendanceModel>> getAllAttendanceForMonth(int year, int month) async {
    final start = '$year-${month.toString().padLeft(2, '0')}-01';
    final lastDay = DateTime(year, month + 1, 0).day;
    final end = '$year-${month.toString().padLeft(2, '0')}-${lastDay.toString().padLeft(2, '0')}';

    final data = await supabase
        .from('attendance')
        .select(_selectWithJoins)
        .gte('date', start)
        .lte('date', end)
        .order('date');

    return (data as List)
        .map((e) => AttendanceModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> approveAttendance(String attendanceId, String approvedBy) async {
    await supabase.from('attendance').update({
      'approved': true,
      'approved_by': approvedBy,
      'approved_at': DateTime.now().toIso8601String(),
    }).eq('id', attendanceId);
  }

  Future<void> markLeave(String userId, DateTime date, {String? remarks}) async {
    final dateStr = date.toIso8601String().split('T').first;
    await supabase.from('attendance').upsert({
      'user_id': userId,
      'date': dateStr,
      'status': 'on_leave',
      'remarks': remarks,
    }, onConflict: 'user_id,date');
  }
}
