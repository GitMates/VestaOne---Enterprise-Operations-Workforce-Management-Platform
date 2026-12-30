class FinanceReminderModel {
  final String id;
  final String head;
  final String title;
  final double? amount;
  final DateTime? dueDate;
  final bool isDone;

  FinanceReminderModel({
    required this.id,
    required this.head,
    required this.title,
    this.amount,
    this.dueDate,
    this.isDone = false,
  });

  factory FinanceReminderModel.fromJson(Map<String, dynamic> json) => FinanceReminderModel(
        id: json['id'] as String,
        head: json['head'] as String? ?? '',
        title: json['title'] as String,
        amount: (json['amount'] as num?)?.toDouble(),
        dueDate: json['due_date'] == null ? null : DateTime.parse(json['due_date'] as String),
        isDone: json['status'] == 'done',
      );
}

/// Indian digit grouping: 300000 -> 3,00,000. Paise only when present.
String formatRupees(double amount) {
  final parts = amount.toStringAsFixed(2).split('.');
  final digits = parts[0];
  var result = digits;
  if (digits.length > 3) {
    final head = digits.substring(0, digits.length - 3).replaceAllMapped(RegExp(r'\B(?=(\d{2})+$)'), (_) => ',');
    result = '$head,${digits.substring(digits.length - 3)}';
  }
  return parts[1] == '00' ? result : '$result.${parts[1]}';
}
