class TaskModel {
  final String id;
  final String taskCode;
  final String title;
  final String? description;
  final String department;
  final String? assignedTo;
  final String? assignedBy;
  final String priority;
  final String visibility;
  final String status;
  final DateTime startDate;
  final DateTime dueDate;
  final String? projectReference;
  final String? remarks;
  final List<String> checklist;
  final String? dependsOnDepartment;
  final String? dependsOnUser;
  final String? dependReason;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Joined fields (from profiles)
  final String? assignedToName;
  final String? assignedByName;
  final String? assignedToDepartment;

  TaskModel({
    required this.id,
    required this.taskCode,
    required this.title,
    this.description,
    required this.department,
    this.assignedTo,
    this.assignedBy,
    required this.priority,
    required this.visibility,
    required this.status,
    required this.startDate,
    required this.dueDate,
    this.projectReference,
    this.remarks,
    this.checklist = const [],
    this.dependsOnDepartment,
    this.dependsOnUser,
    this.dependReason,
    required this.createdAt,
    required this.updatedAt,
    this.assignedToName,
    this.assignedByName,
    this.assignedToDepartment,
  });

  factory TaskModel.fromJson(Map<String, dynamic> json) {
    final checklistRaw = json['checklist'];
    List<String> parsedChecklist = [];
    if (checklistRaw is List) {
      parsedChecklist = checklistRaw.map((e) => e.toString()).toList();
    }

    final assignee = json['assignee'] as Map<String, dynamic>?;
    final creator = json['creator'] as Map<String, dynamic>?;

    return TaskModel(
      id: json['id'] as String,
      taskCode: json['task_code'] as String,
      title: json['title'] as String,
      description: json['description'] as String?,
      department: json['department'] as String,
      assignedTo: json['assigned_to'] as String?,
      assignedBy: json['assigned_by'] as String?,
      priority: json['priority'] as String,
      visibility: json['visibility'] as String,
      status: json['status'] as String,
      startDate: DateTime.parse(json['start_date'] as String),
      dueDate: DateTime.parse(json['due_date'] as String),
      projectReference: json['project_reference'] as String?,
      remarks: json['remarks'] as String?,
      checklist: parsedChecklist,
      dependsOnDepartment: json['depends_on_department'] as String?,
      dependsOnUser: json['depends_on_user'] as String?,
      dependReason: json['depend_reason'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      assignedToName: assignee?['full_name'] as String?,
      assignedToDepartment: assignee?['department_id'] as String?,
      assignedByName: creator?['full_name'] as String?,
    );
  }

  bool get isOverdue {
    if (status == 'completed') return false;
    final now = DateTime.now();
    final endOfDueDate = DateTime(dueDate.year, dueDate.month, dueDate.day, 23, 59, 59);
    return endOfDueDate.isBefore(now);
  }

  bool get isPending => status == 'pending';
  bool get isCompleted => status == 'completed';
  bool get isInProgress => status == 'in_progress';

  String get priorityLabel {
    switch (priority) {
      case 'low':
        return 'Low';
      case 'medium':
        return 'Medium';
      case 'high':
        return 'High';
      case 'critical':
        return 'Critical';
      case 'meetings_appointments':
        return 'Meetings & Appointments';
      case 'personal_task':
        return 'Personal Task';
      case 'clients':
        return 'Clients';
      case 'follow_ups':
        return 'Follow Ups';
      default:
        return priority;
    }
  }
}
