import 'package:flutter/material.dart';

import '../../models/task_model.dart';
import '../../theme/app_theme.dart';

const _amber700 = Color(0xFFB45309);

/// Asks the MD/GM why a task is being sent back. Returns null if cancelled.
Future<String?> showReopenReasonDialog(BuildContext context, TaskModel task) =>
    showDialog<String>(context: context, builder: (_) => _ReopenReasonDialog(task: task));

class _ReopenReasonDialog extends StatefulWidget {
  final TaskModel task;

  const _ReopenReasonDialog({required this.task});

  @override
  State<_ReopenReasonDialog> createState() => _ReopenReasonDialogState();
}

class _ReopenReasonDialogState extends State<_ReopenReasonDialog> {
  final _formKey = GlobalKey<FormState>();
  final _reasonCtrl = TextEditingController();

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState!.validate()) Navigator.pop(context, _reasonCtrl.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final assignee = widget.task.assignedToName;
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      title: const Text(
        'Why are you sending this back?',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.slate900),
      ),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '"${widget.task.title}" will go back to In Progress. ${assignee ?? 'The person doing it'} will see this reason on the task.',
                style: const TextStyle(fontSize: 12, color: AppColors.slate600, height: 1.4),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _reasonCtrl,
                autofocus: true,
                minLines: 3,
                maxLines: 5,
                maxLength: 500,
                style: const TextStyle(fontSize: 13),
                decoration: const InputDecoration(hintText: 'e.g. Photos are missing, please upload them again'),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter a reason' : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: _submit,
          style: ElevatedButton.styleFrom(backgroundColor: _amber700, foregroundColor: Colors.white),
          child: const Text('Send Back'),
        ),
      ],
    );
  }
}

/// Reasons the task was sent back, newest first. Highlighted while the task
/// still needs work, muted once it is completed again.
class ReopenNotesBanner extends StatelessWidget {
  final TaskModel task;

  const ReopenNotesBanner({super.key, required this.task});

  static String _fmt(DateTime d) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    if (task.reopenNotes.isEmpty) return const SizedBox.shrink();
    final active = !task.isCompleted;
    final notes = task.reopenNotes.reversed.toList();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: active ? const Color(0xFFFFFBEB) : AppColors.slate50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: active ? const Color(0xFFFDE68A) : AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, note) in notes.indexed) ...[
            if (i > 0) const Divider(height: 18),
            Text(
              'Sent back by ${note.byName} (${note.byRole}) · ${_fmt(note.at)}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: active && i == 0 ? _amber700 : AppColors.slate500,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              note.reason,
              style: TextStyle(
                fontSize: 13,
                height: 1.4,
                fontWeight: active && i == 0 ? FontWeight.w600 : FontWeight.w400,
                color: active && i == 0 ? AppColors.slate900 : AppColors.slate600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
