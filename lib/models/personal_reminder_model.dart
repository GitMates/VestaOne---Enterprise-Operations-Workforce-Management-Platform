class PersonalReminderModel {
  final String id;
  final String category;
  final String particulars;
  final String remarks;
  final DateTime? dueDate;
  final bool isDone;

  PersonalReminderModel({
    required this.id,
    required this.category,
    required this.particulars,
    required this.remarks,
    this.dueDate,
    this.isDone = false,
  });

  factory PersonalReminderModel.fromJson(Map<String, dynamic> json) => PersonalReminderModel(
        id: json['id'] as String,
        category: json['category'] as String,
        particulars: json['particulars'] as String,
        remarks: json['remarks'] as String,
        dueDate: json['due_date'] == null ? null : DateTime.parse(json['due_date'] as String),
        isDone: json['status'] == 'done',
      );
}
