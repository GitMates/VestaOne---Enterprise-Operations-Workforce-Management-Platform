class AttendanceModel {
  final String id;
  final String userId;
  final DateTime date;
  final DateTime? checkIn;
  final DateTime? checkOut;
  final String status;
  final bool approved;
  final String? approvedBy;
  final DateTime? approvedAt;
  final String? remarks;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Joined
  final String? userName;
  final String? userDepartment;
  final String? userEmployeeCode;
  final String? approvedByName;

  AttendanceModel({
    required this.id,
    required this.userId,
    required this.date,
    this.checkIn,
    this.checkOut,
    required this.status,
    required this.approved,
    this.approvedBy,
    this.approvedAt,
    this.remarks,
    required this.createdAt,
    required this.updatedAt,
    this.userName,
    this.userDepartment,
    this.userEmployeeCode,
    this.approvedByName,
  });

  factory AttendanceModel.fromJson(Map<String, dynamic> json) {
    final user = json['user'] as Map<String, dynamic>?;
    final approver = json['approver'] as Map<String, dynamic>?;

    return AttendanceModel(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      date: DateTime.parse(json['date'] as String),
      checkIn: json['check_in'] != null ? DateTime.parse(json['check_in'] as String) : null,
      checkOut: json['check_out'] != null ? DateTime.parse(json['check_out'] as String) : null,
      status: json['status'] as String,
      approved: json['approved'] as bool? ?? false,
      approvedBy: json['approved_by'] as String?,
      approvedAt: json['approved_at'] != null ? DateTime.parse(json['approved_at'] as String) : null,
      remarks: json['remarks'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      userName: user?['full_name'] as String?,
      userDepartment: user?['department_id'] as String?,
      userEmployeeCode: user?['employee_code'] as String?,
      approvedByName: approver?['full_name'] as String?,
    );
  }

  String? get durationText {
    if (checkIn == null || checkOut == null) return null;
    final diff = checkOut!.difference(checkIn!);
    final hours = diff.inHours;
    final mins = diff.inMinutes % 60;
    return '${hours}h ${mins}m';
  }

  bool get isCheckedIn => checkIn != null && checkOut == null;
  bool get isCompleted => checkIn != null && checkOut != null;
}
