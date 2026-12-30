import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../backend/finance_service.dart';
import '../../models/employee_model.dart';
import '../../models/finance_reminder_model.dart';
import '../../theme/app_theme.dart';
import '../../utils/excel_export.dart';
import 'reminder_widgets.dart';

ExcelSheetData financeSheet(List<FinanceReminderModel> all, {required bool done}) {
  final items = all.where((i) => i.isDone == done).toList();
  return ExcelSheetData(
    name: done ? 'Done' : 'Pending',
    title: 'Finance - ${done ? 'Done' : 'Pending'}',
    headers: const ['S.No', 'Head', 'F. Reminder', 'Due Date', 'Amount (₹)'],
    widths: const [7, 22, 45, 14, 16],
    rows: [
      for (final (i, item) in items.indexed)
        [i + 1, item.head, item.title, item.dueDate == null ? null : formatReminderDate(item.dueDate!), item.amount],
    ],
    totalRow: [null, null, 'Total', null, items.fold<double>(0, (sum, i) => sum + (i.amount ?? 0))],
  );
}

/// Finance card contents for the MD and GM: the GM adds entries for the MD,
/// the MD marks them done.
class FinanceDialog extends StatefulWidget {
  final EmployeeModel user;
  final FinanceService? service;

  const FinanceDialog({super.key, required this.user, this.service});

  @override
  State<FinanceDialog> createState() => _FinanceDialogState();
}

class _FinanceDialogState extends State<FinanceDialog> {
  late final _service = widget.service ?? FinanceService();
  List<FinanceReminderModel> _items = [];
  bool _loading = true;
  bool _showDone = false;
  String? _error;
  final Set<String> _busy = {};

  bool get _isGM => widget.user.isGM;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final items = await _service.getAll();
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

  Future<void> _openForm([FinanceReminderModel? item]) async {
    await showDialog(
      context: context,
      builder: (_) => _FinanceForm(service: _service, item: item, onSaved: _load),
    );
  }

  void _download() {
    try {
      downloadExcel('Finance', [for (final done in [false, true]) financeSheet(_items, done: done)]);
    } catch (e) {
      setState(() => _error = 'Could not create the Excel file: $e');
    }
  }

  Future<void> _confirmDelete(FinanceReminderModel item) async {
    if (await confirmReminderDelete(context, item.title)) await _run(item.id, () => _service.delete(item.id));
  }

  @override
  Widget build(BuildContext context) {
    final items = _items.where((i) => i.isDone == _showDone).toList();
    final doneCount = _items.where((i) => i.isDone).length;
    return ReminderDialogFrame(
      title: 'Finance',
      icon: Icons.account_balance_wallet_outlined,
      color: AppColors.emerald700,
      iconBg: const Color(0xFFD1FAE5),
      loading: _loading,
      error: _error,
      pendingCount: _items.length - doneCount,
      doneCount: doneCount,
      showDone: _showDone,
      onShowDone: (v) => setState(() => _showDone = v),
      onAdd: _isGM ? () => _openForm() : null,
      onDownload: _download,
      emptyText: _showDone
          ? 'Nothing marked done yet'
          : _isGM
              ? 'No pending entries. Click Add to create one for the MD.'
              : 'No pending finance entries',
      child: items.isEmpty ? null : _table(items),
    );
  }

  Widget _table(List<FinanceReminderModel> items) {
    final total = items.fold<double>(0, (sum, i) => sum + (i.amount ?? 0));
    return Table(
        border: TableBorder.all(color: AppColors.slate200),
        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
        columnWidths: const {
          0: FixedColumnWidth(52),
          1: FlexColumnWidth(1.1),
          2: FlexColumnWidth(2.6),
          3: FlexColumnWidth(1),
          4: FixedColumnWidth(104),
        },
        children: [
          TableRow(
            decoration: const BoxDecoration(color: AppColors.slate50),
            children: [
              for (final h in ['S.No', 'Head', 'F. Reminder', 'Amount (₹)', ''])
                _cell(Text(
                  h,
                  textAlign: h.startsWith('Amount') ? TextAlign.right : TextAlign.left,
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.slate600),
                )),
            ],
          ),
          for (final (i, item) in items.indexed) _row(i, item),
          TableRow(
            decoration: const BoxDecoration(color: AppColors.slate50),
            children: [
              const SizedBox.shrink(),
              const SizedBox.shrink(),
              _cell(const Text('Total', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
              _cell(Text(
                formatRupees(total),
                textAlign: TextAlign.right,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              )),
              const SizedBox.shrink(),
            ],
          ),
        ],
      );
  }

  Widget _cell(Widget child) => Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9), child: child);

  TableRow _row(int index, FinanceReminderModel item) {
    final busy = _busy.contains(item.id);
    const text = TextStyle(fontSize: 13, color: AppColors.slate900);
    return TableRow(
      decoration: BoxDecoration(color: index.isEven ? Colors.white : const Color(0xFFFAFAFA)),
      children: [
        _cell(Text('${index + 1}', style: text)),
        _cell(Text(item.head.isEmpty ? '—' : item.head, style: text)),
        _cell(Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.title, style: text.copyWith(fontWeight: FontWeight.w600)),
            if (item.dueDate != null) DueDateLine(dueDate: item.dueDate!, isDone: item.isDone),
          ],
        )),
        _cell(Text(item.amount == null ? '—' : formatRupees(item.amount!), textAlign: TextAlign.right, style: text)),
        if (widget.user.isMD)
          Center(
            child: DoneButton(
              isDone: item.isDone,
              onPressed: busy ? null : () => _run(item.id, () => _service.setDone(item.id, !item.isDone)),
            ),
          )
        else if (_isGM && !item.isDone)
          Center(
            child: EditDeleteButtons(
              onEdit: busy ? null : () => _openForm(item),
              onDelete: busy ? null : () => _confirmDelete(item),
            ),
          )
        else
          _cell(const Text('Done', style: TextStyle(fontSize: 12, color: AppColors.emerald700))),
      ],
    );
  }
}

class _FinanceForm extends StatefulWidget {
  final FinanceService service;
  final FinanceReminderModel? item;
  final Future<void> Function() onSaved;

  const _FinanceForm({required this.service, required this.item, required this.onSaved});

  @override
  State<_FinanceForm> createState() => _FinanceFormState();
}

class _FinanceFormState extends State<_FinanceForm> {
  final _formKey = GlobalKey<FormState>();
  final _headFocus = FocusNode();
  late final _head = TextEditingController(text: widget.item?.head);
  late final _title = TextEditingController(text: widget.item?.title);
  late final _amount = TextEditingController(
    text: widget.item?.amount == null ? '' : formatRupees(widget.item!.amount!),
  );
  late DateTime? _dueDate = widget.item?.dueDate;
  bool _saving = false;
  String? _message;
  bool _failed = false;

  @override
  void dispose() {
    _headFocus.dispose();
    _head.dispose();
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  double? get _amountValue => double.tryParse(_amount.text.replaceAll(',', '').trim());

  Future<void> _save({bool addAnother = false}) async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _message = null;
    });
    final title = _title.text.trim();
    try {
      final item = widget.item;
      if (item == null) {
        await widget.service.create(head: _head.text.trim(), title: title, amount: _amountValue, dueDate: _dueDate);
      } else {
        await widget.service.update(item.id, head: _head.text.trim(), title: title, amount: _amountValue, dueDate: _dueDate);
      }
      widget.onSaved();
      if (!mounted) return;
      if (!addAnother) {
        Navigator.pop(context);
        return;
      }
      _formKey.currentState!.reset();
      _head.clear();
      _title.clear();
      _amount.clear();
      setState(() {
        _dueDate = null;
        _saving = false;
        _failed = false;
        _message = 'Added "$title"';
      });
      _headFocus.requestFocus();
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
        editing ? 'Edit Finance Entry' : 'Add Finance Entry for MD',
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
                _label('Head'),
                TextFormField(
                  key: const ValueKey('finance-head'),
                  controller: _head,
                  focusNode: _headFocus,
                  autofocus: true,
                  style: const TextStyle(fontSize: 13),
                  decoration: const InputDecoration(hintText: 'e.g. NUHA & CO'),
                ),
                _label('F. Reminder *'),
                TextFormField(
                  key: const ValueKey('finance-title'),
                  controller: _title,
                  style: const TextStyle(fontSize: 13),
                  decoration: const InputDecoration(hintText: 'e.g. Credit card payment'),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Please enter the reminder' : null,
                ),
                _label('Amount (₹)'),
                TextFormField(
                  key: const ValueKey('finance-amount'),
                  controller: _amount,
                  style: const TextStyle(fontSize: 13),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                  decoration: const InputDecoration(hintText: 'e.g. 25,000'),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return null;
                    final value = _amountValue;
                    if (value == null) return 'Please enter a valid amount';
                    return value >= 1e12 ? 'This amount is too large' : null;
                  },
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
