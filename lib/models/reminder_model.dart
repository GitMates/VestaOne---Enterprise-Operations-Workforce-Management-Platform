class ReminderModel {
  final String id;
  final String title;
  final String? description;
  final DateTime dueDate;
  final String priority;
  final String status;
  final String createdBy;
  final String assignedTo;
  final DateTime? completedAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  // Joined
  final String? createdByName;
  final String? assignedToName;

  ReminderModel({
    required this.id,
    required this.title,
    this.description,
    required this.dueDate,
    required this.priority,
    required this.status,
    required this.createdBy,
    required this.assignedTo,
    this.completedAt,
    required this.createdAt,
    required this.updatedAt,
    this.createdByName,
    this.assignedToName,
  });

  factory ReminderModel.fromJson(Map<String, dynamic> json) {
    final creator = json['creator'] as Map<String, dynamic>?;
    final assignee = json['assignee'] as Map<String, dynamic>?;

    return ReminderModel(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String?,
      dueDate: DateTime.parse(json['due_date'] as String),
      priority: json['priority'] as String? ?? 'medium',
      status: json['status'] as String? ?? 'pending',
      createdBy: json['created_by'] as String,
      assignedTo: json['assigned_to'] as String,
      completedAt: json['completed_at'] != null ? DateTime.parse(json['completed_at'] as String) : null,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
      createdByName: creator?['full_name'] as String?,
      assignedToName: assignee?['full_name'] as String?,
    );
  }

  bool get isPending => status == 'pending';
  bool get isCompleted => status == 'completed';
  bool get isDismissed => status == 'dismissed';

  int get daysRemaining {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final due = DateTime(dueDate.year, dueDate.month, dueDate.day);
    return due.difference(today).inDays;
  }

  bool get isDueToday => isPending && daysRemaining == 0;
  bool get isDueTomorrow => isPending && daysRemaining == 1;
  bool get isOverdue => daysRemaining < 0 && isPending;

  bool get isExpiredCompleted {
    if (!isCompleted) return false;
    final reference = completedAt ?? updatedAt;
    return DateTime.now().isAfter(reference.add(const Duration(days: 1)));
  }

  ReminderModel copyWith({
    String? status,
    DateTime? completedAt,
  }) {
    return ReminderModel(
      id: id,
      title: title,
      description: description,
      dueDate: dueDate,
      priority: priority,
      status: status ?? this.status,
      createdBy: createdBy,
      assignedTo: assignedTo,
      completedAt: completedAt ?? this.completedAt,
      createdAt: createdAt,
      updatedAt: updatedAt,
      createdByName: createdByName,
      assignedToName: assignedToName,
    );
  }

  String get daysRemainingText {
    final d = daysRemaining;
    if (d < 0) return '${d.abs()} day${d.abs() == 1 ? '' : 's'} overdue';
    if (d == 0) return 'Due today';
    if (d == 1) return 'Due tomorrow';
    return '$d days left';
  }

  int get sortWeight {
    if (isCompleted || isDismissed) return 9999;
    final priorityWeight = switch (priority) {
      'high' => 0,
      'medium' => 1,
      'low' => 2,
      _ => 1,
    };
    return (daysRemaining * 10) + priorityWeight;
  }
}
