class QueryModel {
  final String id;
  final String queryCode;
  final String taskId;
  final String raisedBy;
  final String? assignedToUser;
  final String? assignedToDepartment;
  final String reason;
  final String status;
  final String? resolution;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? resolvedAt;

  // Joined fields
  final String? raisedByName;
  final String? assignedToName;
  final String? taskTitle;

  QueryModel({
    required this.id,
    required this.queryCode,
    required this.taskId,
    required this.raisedBy,
    this.assignedToUser,
    this.assignedToDepartment,
    required this.reason,
    required this.status,
    this.resolution,
    required this.createdAt,
    required this.updatedAt,
    this.resolvedAt,
    this.raisedByName,
    this.assignedToName,
    this.taskTitle,
  });

  factory QueryModel.fromJson(Map<String, dynamic> json) {
    final raiser = json['raiser'] as Map<String, dynamic>?;
    final assignee = json['assignee'] as Map<String, dynamic>?;
    final task = json['task'] as Map<String, dynamic>?;

    return QueryModel(
      id: json['id'] as String,
      queryCode: json['query_code'] as String,
      taskId: json['task_id'] as String,
      raisedBy: json['raised_by'] as String,
      assignedToUser: json['assigned_to_user'] as String?,
      assignedToDepartment: json['assigned_to_department'] as String?,
      reason: json['reason'] as String,
      status: json['status'] as String,
      resolution: json['resolution'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      resolvedAt: json['resolved_at'] != null
          ? DateTime.parse(json['resolved_at'] as String)
          : null,
      raisedByName: raiser?['full_name'] as String?,
      assignedToName: assignee?['full_name'] as String?,
      taskTitle: task?['title'] as String?,
    );
  }

  bool get isOpen => status == 'open';
  bool get isResolved => status == 'resolved';
  bool get isEscalated => status == 'escalated';
}
