import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../theme/app_theme.dart';

/// Shared pieces of the Finance, Personal Tasks, Clients and Follow Ups popups.

String reminderErrorText(Object e) {
  if (e is! PostgrestException) return '$e'.replaceFirst('Exception: ', '');
  // No row came back: it was marked done or removed in the meantime
  if (e.code == 'PGRST116') return 'This entry was already marked done or removed';
  return e.message;
}

String formatReminderDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// "Due dd/mm/yyyy" line under an entry, red once a pending entry is overdue.
class DueDateLine extends StatelessWidget {
  final DateTime dueDate;
  final bool isDone;

  const DueDateLine({super.key, required this.dueDate, required this.isDone});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final overdue = !isDone && dueDate.isBefore(DateTime(now.year, now.month, now.day));
    return Text(
      'Due ${formatReminderDate(dueDate)}${overdue ? ' · Overdue' : ''}',
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: overdue ? AppColors.red600 : AppColors.slate500),
    );
  }
}

/// Optional due date picker used in the add/edit forms.
class DueDateField extends StatelessWidget {
  final DateTime? value;
  final ValueChanged<DateTime?> onChanged;

  const DueDateField({super.key, required this.value, required this.onChanged});

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: value ?? now,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null && context.mounted) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) => Row(
        children: [
          OutlinedButton.icon(
            onPressed: () => _pick(context),
            icon: const Icon(Icons.calendar_today_outlined, size: 14),
            label: Text(value == null ? 'No due date' : formatReminderDate(value!)),
          ),
          if (value != null)
            IconButton(
              onPressed: () => onChanged(null),
              icon: const Icon(Icons.close, size: 16),
              tooltip: 'Remove due date',
            ),
        ],
      );
}

/// Popup frame: title bar with Add, Pending/Done tabs, then [child].
class ReminderDialogFrame extends StatelessWidget {
  final String title;
  final IconData icon;
  final Color color;
  final Color iconBg;
  final bool loading;
  final String? error;
  final int pendingCount;
  final int doneCount;
  final bool showDone;
  final ValueChanged<bool> onShowDone;
  final VoidCallback? onAdd;

  /// Downloads the whole list, Pending and Done. Web only.
  final VoidCallback onDownload;
  final Widget? child;
  final String emptyText;

  const ReminderDialogFrame({
    super.key,
    required this.title,
    required this.icon,
    required this.color,
    required this.iconBg,
    required this.loading,
    required this.error,
    required this.pendingCount,
    required this.doneCount,
    required this.showDone,
    required this.onShowDone,
    required this.onAdd,
    required this.onDownload,
    required this.child,
    required this.emptyText,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: Container(
        width: size.width > 900 ? 820.0 : size.width * 0.92,
        constraints: BoxConstraints(maxHeight: size.height * 0.85),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.slate200))),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: iconBg, borderRadius: BorderRadius.circular(8)),
                    child: Icon(icon, size: 18, color: color),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.slate900)),
                        Text(
                          loading ? 'Loading...' : '$pendingCount pending',
                          style: const TextStyle(fontSize: 12, color: AppColors.slate500),
                        ),
                      ],
                    ),
                  ),
                  if (kIsWeb) ...[
                    Tooltip(
                      message: 'Download as Excel',
                      child: OutlinedButton.icon(
                        onPressed: pendingCount + doneCount == 0 ? null : onDownload,
                        icon: const Icon(Icons.download_outlined, size: 16),
                        label: const Text('Excel'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (onAdd != null) ...[
                    ElevatedButton.icon(
                      onPressed: onAdd,
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Add'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close, size: 20, color: AppColors.slate500),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.slate100,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.slate200),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [_tab('Pending', pendingCount, false), const SizedBox(width: 2), _tab('Done', doneCount, true)],
                ),
              ),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                child: Text(error!, style: const TextStyle(fontSize: 12, color: AppColors.red600)),
              ),
            if (loading)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
            else if (child == null)
              Padding(
                padding: const EdgeInsets.all(40),
                child: Center(
                  child: Text(emptyText, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppColors.slate500)),
                ),
              )
            else
              Flexible(child: SingleChildScrollView(padding: const EdgeInsets.all(20), child: child)),
          ],
        ),
      ),
    );
  }

  Widget _tab(String label, int count, bool done) {
    final active = showDone == done;
    return InkWell(
      onTap: () => onShowDone(done),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          boxShadow: active ? [BoxShadow(color: Colors.black.withAlpha(13), blurRadius: 2, offset: const Offset(0, 1))] : null,
        ),
        child: Text(
          loading ? label : '$label ($count)',
          style: TextStyle(
            fontSize: 12,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
            color: active ? AppColors.slate900 : AppColors.slate600,
          ),
        ),
      ),
    );
  }
}

/// Small icon button used in the action column.
Widget _iconAction(IconData icon, Color color, Color bg, String tooltip, VoidCallback? onPressed) => IconButton(
      onPressed: onPressed,
      icon: Icon(icon, size: 15, color: onPressed == null ? AppColors.slate400 : color),
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
      style: IconButton.styleFrom(
        backgroundColor: bg,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
      ),
    );

/// Green tick to mark an entry done, or Undo once it is done.
class DoneButton extends StatelessWidget {
  final bool isDone;
  final VoidCallback? onPressed;

  const DoneButton({super.key, required this.isDone, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    if (!isDone) return _iconAction(Icons.check, AppColors.emerald700, AppColors.emerald50, 'Mark as done', onPressed);
    const color = Color(0xFFB45309);
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.replay, size: 14),
      label: const Text('Undo'),
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        disabledForegroundColor: AppColors.slate400,
        side: BorderSide(color: color.withAlpha(80)),
        minimumSize: const Size(0, 30),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: 11, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class EditDeleteButtons extends StatelessWidget {
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const EditDeleteButtons({super.key, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _iconAction(Icons.edit_outlined, AppColors.blue700, AppColors.blue50, 'Edit', onEdit),
          const SizedBox(width: 6),
          _iconAction(Icons.delete_outline, AppColors.red600, AppColors.red50, 'Delete', onDelete),
        ],
      );
}

Future<bool> confirmReminderDelete(BuildContext context, String name) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        title: const Text('Delete this entry?', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        content: Text('"$name" will be removed from the list.', style: const TextStyle(fontSize: 13)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.red600),
            child: const Text('Delete'),
          ),
        ],
      ),
    ) ??
    false;
