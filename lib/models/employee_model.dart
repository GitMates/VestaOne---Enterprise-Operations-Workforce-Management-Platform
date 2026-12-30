class EmployeeModel {
  final String id;
  final String employeeCode;
  final String fullName;
  final String email;
  final String? mobile;
  final String roleId;
  final String? departmentId;
  final String? designation;
  final String? reportingManagerId;
  final DateTime? joiningDate;
  final String status;
  final DateTime createdAt;
  final DateTime updatedAt;

  EmployeeModel({
    required this.id,
    required this.employeeCode,
    required this.fullName,
    required this.email,
    this.mobile,
    required this.roleId,
    this.departmentId,
    this.designation,
    this.reportingManagerId,
    this.joiningDate,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  factory EmployeeModel.fromJson(Map<String, dynamic> json) {
    return EmployeeModel(
      id: json['id'] as String,
      employeeCode: json['employee_code'] as String,
      fullName: json['full_name'] as String,
      email: json['email'] as String,
      mobile: json['mobile'] as String?,
      roleId: json['role_id'] as String,
      departmentId: json['department_id'] as String?,
      designation: json['designation'] as String?,
      reportingManagerId: json['reporting_manager_id'] as String?,
      joiningDate: json['joining_date'] != null
          ? DateTime.parse(json['joining_date'] as String)
          : null,
      status: json['status'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'employee_code': employeeCode,
      'full_name': fullName,
      'email': email,
      'mobile': mobile,
      'role_id': roleId,
      'department_id': departmentId,
      'designation': designation,
      'reporting_manager_id': reportingManagerId,
      'joining_date': joiningDate?.toIso8601String().split('T').first,
      'status': status,
    };
  }

  String get roleName {
    switch (roleId) {
      case 'md':
        return 'Managing Director';
      case 'gm':
        return 'General Manager';
      case 'hod':
        return 'HOD';
      default:
        return roleId;
    }
  }

  bool get isActive => status == 'active';
  bool get isPending => status == 'pending';
  /// The matrix group of the MD/GM; null for staff, who belong to a department.
  String? get executiveGroup => isMD
      ? 'Managing Director'
      : isGM
          ? 'General Manager'
          : null;

  bool get isMD => roleId == 'md';
  bool get isGM => roleId == 'gm';
  bool get isHOD => roleId == 'hod';

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return fullName.substring(0, fullName.length >= 2 ? 2 : 1).toUpperCase();
  }
}
