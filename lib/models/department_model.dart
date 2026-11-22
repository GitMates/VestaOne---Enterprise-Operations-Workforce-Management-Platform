class DepartmentModel {
  final String id;
  final String code;
  final String name;
  final String? headEmployeeId;
  final String description;
  final bool active;
  final DateTime createdAt;
  final DateTime updatedAt;

  DepartmentModel({
    required this.id,
    required this.code,
    required this.name,
    this.headEmployeeId,
    required this.description,
    required this.active,
    required this.createdAt,
    required this.updatedAt,
  });

  factory DepartmentModel.fromJson(Map<String, dynamic> json) {
    return DepartmentModel(
      id: json['id'] as String,
      code: json['code'] as String,
      name: json['name'] as String,
      headEmployeeId: json['head_employee_id'] as String?,
      description: json['description'] as String? ?? '',
      active: json['active'] as bool? ?? true,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}
