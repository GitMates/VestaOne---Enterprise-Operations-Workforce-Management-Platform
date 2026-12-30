import 'package:flutter/material.dart';

import '../../backend/personal_reminder_service.dart';
import '../../models/employee_model.dart';
import '../../models/personal_reminder_model.dart';
import '../../theme/app_theme.dart';
import '../../utils/excel_export.dart';
import 'reminder_widgets.dart';

/// [first] (the card's own name) first, then the rest in the order first used.
List<String> _orderedParticulars(Iterable<PersonalReminderModel> items, String first) {
  final names = {for (final i in items) i.particulars};
  return [if (names.remove(first)) first, ...names];
}

ExcelSheetData personalSheet(List<PersonalReminderModel> all, {required String title, required bool done}) {
  final items = all.where((i) => i.isDone == done).toList();
  return ExcelSheetData(
    name: done ? 'Done' : 'Pending',
    title: '$title - ${done ? 'Done' : 'Pending'}',
    headers: const ['S.No', 'Particulars', 'Remarks', 'Due Date'],
    widths: const [7, 28, 55, 14],
    mergeColumn: 1,
    rows: [
      for (final name in _orderedParticulars(items, title))
        for (final (i, item) in items.where((i) => i.particulars == name).indexed)
          [i + 1, name, item.remarks, item.dueDate == null ? null : formatReminderDate(item.dueDate!)],
    ],
  );
}

/// Personal Tasks, Clients or Follow Ups list, laid out like the MD's sheet:
/// S.No (restarting per particulars), Particulars, Remarks.
class PersonalRemindersDialog extends StatefulWidget {
  final EmployeeModel user;
  final String category;

  /// Card name, also the default particulars.
  final String title;
  final IconData icon;
  final Color color;
  final Color iconBg;
  final PersonalReminderService? service;

  const PersonalRemindersDialog({
    super.key,
    required this.user,
    required this.category,
    required this.title,
    required this.icon,
    required this.color,
    required this.iconBg,
    this.service,
  });

  @override
  State<PersonalRemindersDialog> createState() => _PersonalRemindersDialogState();
}

class _PersonalRemindersDialogState extends State<PersonalRemindersDialog> {
  late final _service = widget.service ?? PersonalReminderService();
  List<PersonalReminderModel> _items = [];
  bool _loading = true;
  bool _showDone = false;
  String? _error;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await _service.getByCategory(widget.category);
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = reminderErrorText(e);
      });
    }
  }

  Future<void> _run(String id, Future<void> Function() action) async {
    if (!_busy.add(id)) return;
    setState(() {});
    String? error;
    try {
      await action();
    } catch (e) {
      error = reminderErrorText(e);
    }
    _busy.remove(id);
    await _load();
    if (mounted && error != null) setState(() => _error = error);
  }

  List<String> _particulars(Iterable<PersonalReminderModel> items) => _orderedParticulars(items, widget.title);

  Future<void> _openForm([PersonalReminderModel? item]) => showDialog(
        context: context,
        builder: (_) => _PersonalReminderForm(
          service: _service,
          category: widget.category,
          title: widget.title,
          suggestions: {widget.title, ..._particulars(_items)}.toList(),
          item: item,
          onSaved: _load,
        ),
      );

  void _download() {
    try {
      downloadExcel(widget.title, [for (final done in [false, true]) personalSheet(_items, title: widget.title, done: done)]);
    } catch (e) {
      setState(() => _error = 'Could not create the Excel file: $e');
    }
  }

  Future<void> _delete(PersonalReminderModel item) async {
    if (await confirmReminderDelete(context, item.remarks)) await _run(item.id, () => _service.delete(item.id));
  }

  @override
  Widget build(BuildContext context) {
    final items = _items.where((i) => i.isDone == _showDone).toList();
    final doneCount = _items.where((i) => i.isDone).length;
    return ReminderDialogFrame(
      title: widget.title,
      icon: widget.icon,
      color: widget.color,
      iconBg: widget.iconBg,
      loading: _loading,
      error: _error,
      pendingCount: _items.length - doneCount,
      doneCount: doneCount,
      showDone: _showDone,
      onShowDone: (v) => setState(() => _showDone = v),
      onAdd: () => _openForm(),
      onDownload: _download,
      emptyText: _showDone ? 'Nothing marked done yet' : 'No pending entries. Click Add to create one.',
      child: items.isEmpty ? null : _table(items),
    );
  }

  Widget _table(List<PersonalReminderModel> items) {
    const header = TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.slate600);
    final showActions = widget.user.isMD || !_showDone;
    return Table(
      border: const TableBorder(
        top: BorderSide(color: AppColors.slate200),
        bottom: BorderSide(color: AppColors.slate200),
        left: BorderSide(color: AppColors.slate200),
        right: BorderSide(color: AppColors.slate200),
        verticalInside: BorderSide(color: AppColors.slate200),
      ),
      columnWidths: {
        0: const FixedColumnWidth(52),
        1: const FlexColumnWidth(1.2),
        2: const FlexColumnWidth(2.4),
        if (showActions) 3: FixedColumnWidth(widget.user.isMD && !_showDone ? 128 : 104),
      },
      children: [
        TableRow(
          decoration: const BoxDecoration(color: AppColors.slate50),
          children: [
            for (final h in ['S.No', 'Particulars', 'Remarks', if (showActions) ''])
              Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9), child: Text(h, style: header)),
          ],
        ),
        for (final name in _particulars(items)) ..._groupRows(name, items.where((i) => i.particulars == name).toList(), showActions),
      ],
    );
  }

  List<TableRow> _groupRows(String name, List<PersonalReminderModel> group, bool showActions) {
    const text = TextStyle(fontSize: 13, color: AppColors.slate900);
    // Table has no row span: the particulars cells share a background without
    // lines between them and only the middle one is labelled.
    final labelRow = (group.length - 1) ~/ 2;
    return [
      for (final (i, item) in group.indexed)
        TableRow(
          children: [
            _cell(Text('${i + 1}', style: text)),
            _cell(
              i == labelRow
                  ? Text(name, textAlign: TextAlign.center, style: text.copyWith(fontWeight: FontWeight.w700))
                  : const SizedBox.shrink(),
              alignment: Alignment.center,
              color: AppColors.slate100,
              line: i == 0,
            ),
            _cell(Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.remarks, style: text),
                if (item.dueDate != null) DueDateLine(dueDate: item.dueDate!, isDone: item.isDone),
              ],
            )),
            if (showActions) _cell(_actions(item), alignment: Alignment.center),
          ],
        ),
    ];
  }

  Widget _cell(Widget child, {Alignment alignment = Alignment.centerLeft, Color? color, bool line = true}) => TableCell(
        verticalAlignment: TableCellVerticalAlignment.intrinsicHeight,
        child: Container(
          alignment: alignment,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: color,
            border: line ? const Border(top: BorderSide(color: AppColors.slate200)) : null,
          ),
          child: child,
        ),
      );

  Widget _actions(PersonalReminderModel item) {
    final busy = _busy.contains(item.id);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.user.isMD)
          DoneButton(
            isDone: item.isDone,
            onPressed: busy ? null : () => _run(item.id, () => _service.setDone(item.id, !item.isDone)),
          ),
        if (!item.isDone) ...[
          if (widget.user.isMD) const SizedBox(width: 6),
          EditDeleteButtons(onEdit: busy ? null : () => _openForm(item), onDelete: busy ? null : () => _delete(item)),
        ],
      ],
    );
  }
}

class _PersonalReminderForm extends StatefulWidget {
  final PersonalReminderService service;
  final String category;
  final String title;
  final List<String> suggestions;
  final PersonalReminderModel? item;
  final Future<void> Function() onSaved;

  const _PersonalReminderForm({
    required this.service,
    required this.category,
    required this.title,
    required this.suggestions,
    required this.item,
    required this.onSaved,
  });

  @override
  State<_PersonalReminderForm> createState() => _PersonalReminderFormState();
}

class _PersonalReminderFormState extends State<_PersonalReminderForm> {
  final _formKey = GlobalKey<FormState>();
  final _remarksFocus = FocusNode();
  late final _particulars = TextEditingController(text: widget.item?.particulars ?? widget.title);
  late final _remarks = TextEditingController(text: widget.item?.remarks);
  late final _suggestions = [...widget.suggestions];
  late DateTime? _dueDate = widget.item?.dueDate;
  bool _saving = false;
  String? _message;
  bool _failed = false;

  @override
  void dispose() {
    _remarksFocus.dispose();
    _particulars.dispose();
    _remarks.dispose();
    super.dispose();
  }

  Future<void> _save({bool addAnother = false}) async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _message = null;
    });
    // Reuse an existing name typed in different case, so it stays one group
    final typed = _particulars.text.trim();
    final particulars = _suggestions.firstWhere((s) => s.toLowerCase() == typed.toLowerCase(), orElse: () => typed);
    final remarks = _remarks.text.trim();
    try {
      final item = widget.item;
      if (item == null) {
        await widget.service.create(category: widget.category, particulars: particulars, remarks: remarks, dueDate: _dueDate);
      } else {
        await widget.service.update(item.id, particulars: particulars, remarks: remarks, dueDate: _dueDate);
      }
      widget.onSaved();
      if (!mounted) return;
      if (!addAnother) {
        Navigator.pop(context);
        return;
      }
      // Particulars stays, as the next entry is usually for the same one
      _remarks.clear();
      setState(() {
        _dueDate = null;
        if (!_suggestions.contains(particulars)) _suggestions.add(particulars);
        _saving = false;
        _failed = false;
        _message = 'Added "$remarks"';
      });
      _remarksFocus.requestFocus();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _failed = true;
        _message = reminderErrorText(e);
      });
    }
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 6),
        child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700)),
      );

  @override
  Widget build(BuildContext context) {
    final editing = widget.item != null;
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      title: Text(
        editing ? 'Edit Entry' : 'Add to ${widget.title}',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.slate900),
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _label('Particulars *'),
                TextFormField(
                  key: const ValueKey('personal-particulars'),
                  controller: _particulars,
                  style: const TextStyle(fontSize: 13),
                  decoration: const InputDecoration(hintText: 'Choose below or type your own'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter the particulars' : null,
                ),
                if (_suggestions.length > 1 || _suggestions.first != _particulars.text) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final s in _suggestions)
                        InkWell(
                          onTap: () => setState(() => _particulars.text = s),
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: AppColors.slate100,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: AppColors.slate200),
                            ),
                            child: Text(s, style: const TextStyle(fontSize: 12, color: AppColors.slate700)),
                          ),
                        ),
                    ],
                  ),
                ],
                _label('Remarks *'),
                TextFormField(
                  key: const ValueKey('personal-remarks'),
                  controller: _remarks,
                  focusNode: _remarksFocus,
                  autofocus: true,
                  minLines: 1,
                  maxLines: 3,
                  style: const TextStyle(fontSize: 13),
                  decoration: const InputDecoration(hintText: 'e.g. Kovai land details'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter the remarks' : null,
                ),
                _label('Due Date (optional)'),
                DueDateField(value: _dueDate, onChanged: (d) => setState(() => _dueDate = d)),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(_message!, style: TextStyle(fontSize: 12, color: _failed ? AppColors.red600 : AppColors.emerald700)),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: Text(editing ? 'Cancel' : 'Close')),
        if (!editing)
          OutlinedButton(onPressed: _saving ? null : () => _save(addAnother: true), child: const Text('Save & Add Another')),
        ElevatedButton(onPressed: _saving ? null : _save, child: const Text('Save')),
      ],
    );
  }
}
