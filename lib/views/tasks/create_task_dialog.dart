import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../backend/department_service.dart';
import '../../backend/employee_service.dart';
import '../../backend/task_service.dart';
import '../../models/department_model.dart';
import '../../models/employee_model.dart';
import '../../theme/app_theme.dart';

class CreateTaskDialog extends StatefulWidget {
  final EmployeeModel currentUser;

  const CreateTaskDialog({super.key, required this.currentUser});

  static Future<bool?> show(BuildContext context, EmployeeModel currentUser) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CreateTaskDialog(currentUser: currentUser),
    );
  }

  @override
  State<CreateTaskDialog> createState() => _CreateTaskDialogState();
}

class _CreateTaskDialogState extends State<CreateTaskDialog> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtl = TextEditingController();
  final _descCtl = TextEditingController();
  final _projectRefCtl = TextEditingController(text: 'Vesta Prakriti Phase II');
  final _remarksCtl = TextEditingController();

  final _taskService = TaskService();
  final _employeeService = EmployeeService();
  final _departmentService = DepartmentService();

  String? _department;
  String? _assignToId;
  String _assignToLabel = 'Self';
  String _priority = 'Medium';
  bool _isPrivate = false;
  DateTime _startDate = DateTime.now();
  DateTime _dueDate = DateTime.now();
  bool _saving = false;

  List<EmployeeModel> _employees = [];
  List<DepartmentModel> _departments = [];
  bool _loadingData = true;

  final List<TextEditingController> _checklistCtls = [TextEditingController()];
  final List<FocusNode> _checklistFocusNodes = [FocusNode()];

  bool get _isMD => widget.currentUser.isMD;
  bool get _isGM => widget.currentUser.isGM;
  bool get _isAssignToSelf => _assignToId == null || _assignToId == widget.currentUser.id;

  bool get _isAssignToMD {
    if (_assignToId == null) return false;
    final target = _employees.where((e) => e.id == _assignToId);
    return target.isNotEmpty && target.first.isMD;
  }

  List<String> get _priorityOptions {
    final base = ['Low', 'Medium', 'High', 'Critical'];
    if (_isMD && _isAssignToSelf) {
      return [...base, 'Meetings & Appointments', 'Personal Task', 'Clients', 'Follow Ups'];
    }
    if (_isGM && _isAssignToMD) {
      return [...base, 'Meetings & Appointments'];
    }
    return base;
  }

  List<String> get _departmentNames => _departments.map((d) => d.name).toList();

  @override
  void initState() {
    super.initState();
    _assignToId = widget.currentUser.id;
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final results = await Future.wait([
        _employeeService.getAllEmployees(),
        _departmentService.getActiveDepartments(),
      ]);
      _employees = (results[0] as List<EmployeeModel>).where((e) => e.isActive).toList();
      _departments = results[1] as List<DepartmentModel>;
      _loadingData = false;
      if (_departments.isNotEmpty && _department == null) {
        _onDepartmentChanged(_departments.first.name);
      } else {
        setState(() {});
      }
    } catch (_) {
      setState(() => _loadingData = false);
    }
  }

  Future<void> _showAddDepartmentDialog() async {
    final nameCtl = TextEditingController();
    final codeCtl = TextEditingController();
    final descCtl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    final result = await showDialog<DepartmentModel>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        child: Container(
          width: 420,
          padding: const EdgeInsets.all(24),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.blue50,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(Icons.add_business, size: 18, color: AppColors.blue700),
                    ),
                    const SizedBox(width: 10),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Add Department', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.slate900)),
                        Text('Create a new organizational department', style: TextStyle(fontSize: 11, color: AppColors.slate500)),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                const Text('Department Name', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: nameCtl,
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                  style: const TextStyle(fontSize: 13),
                  decoration: const InputDecoration(
                    hintText: 'e.g. Operations',
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Code', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: codeCtl,
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
                  textCapitalization: TextCapitalization.characters,
                  inputFormatters: [LengthLimitingTextInputFormatter(10)],
                  style: const TextStyle(fontSize: 13, fontFamily: 'monospace'),
                  decoration: const InputDecoration(
                    hintText: 'e.g. OPS',
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
                const SizedBox(height: 14),
                const Text('Description', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: descCtl,
                  maxLines: 2,
                  style: const TextStyle(fontSize: 13),
                  decoration: const InputDecoration(
                    hintText: 'Brief department description...',
                    contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    SizedBox(
                      height: 36,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: 36,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          if (!formKey.currentState!.validate()) return;
                          try {
                            final dept = await _departmentService.createDepartment(
                              code: codeCtl.text.trim().toUpperCase(),
                              name: nameCtl.text.trim(),
                              description: descCtl.text.trim(),
                            );
                            if (ctx.mounted) Navigator.of(ctx).pop(dept);
                          } catch (e) {
                            if (ctx.mounted) {
                              ScaffoldMessenger.of(ctx).showSnackBar(
                                SnackBar(
                                  content: Text('Failed: $e'),
                                  backgroundColor: AppColors.red600,
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.add, size: 14),
                        label: const Text('Create'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (result != null) {
      setState(() {
        _departments.add(result);
        _department = result.name;
      });
    }
  }

  List<EmployeeModel> get _employeesForSelectedDept {
    if (_department == null) return [];

    if (_department == 'Managing Director') {
      return _employees.where((e) => e.isMD).toList();
    }
    if (_department == 'General Manager') {
      return _employees.where((e) => e.isGM).toList();
    }

    final deptModel = _departments.where((d) => d.name == _department);
    if (deptModel.isEmpty) return [];
    final deptId = deptModel.first.id;
    return _employees.where((e) => e.departmentId == deptId).toList();
  }

  void _onDepartmentChanged(String dept) {
    setState(() {
      _department = dept;

      final deptEmps = _employeesForSelectedDept;

      if (dept == 'Managing Director') {
        final md = deptEmps.firstOrNull;
        if (md != null) {
          _assignToId = md.id;
          _assignToLabel = md.id == widget.currentUser.id
              ? 'Self (${md.fullName})'
              : md.fullName;
        }
      } else if (dept == 'General Manager') {
        final gm = deptEmps.firstOrNull;
        if (gm != null) {
          _assignToId = gm.id;
          _assignToLabel = gm.id == widget.currentUser.id
              ? 'Self (${gm.fullName})'
              : gm.fullName;
        }
      } else {
        // Reset to self if current assignee is not in this department
        final currentInDept = deptEmps.any((e) => e.id == _assignToId);
        if (!currentInDept) {
          final selfInDept = deptEmps.any((e) => e.id == widget.currentUser.id);
          if (selfInDept) {
            _assignToId = widget.currentUser.id;
            _assignToLabel = 'Self (${widget.currentUser.fullName})';
          } else if (deptEmps.isNotEmpty) {
            _assignToId = deptEmps.first.id;
            _assignToLabel = '${deptEmps.first.fullName} (${deptEmps.first.roleName})';
          } else {
            _assignToId = null;
            _assignToLabel = 'No active members in this department';
          }
        }
      }

      if (!_priorityOptions.contains(_priority)) {
        _priority = 'Medium';
      }
      if (!_isAssignToSelf) _isPrivate = false;
    });
  }

  List<_PickerItem> get _assignOptions {
    if (_department == null) {
      return [_PickerItem(widget.currentUser.id, 'Self (${widget.currentUser.fullName})')];
    }

    // For MD/GM departments, only the executive themselves
    if (_department == 'Managing Director' || _department == 'General Manager') {
      final deptEmps = _employeesForSelectedDept;
      if (deptEmps.isEmpty) return [];
      return deptEmps.map((e) {
        final label = e.id == widget.currentUser.id
            ? 'Self (${e.fullName})'
            : '${e.fullName} (${e.roleName})';
        return _PickerItem(e.id, label);
      }).toList();
    }

    // For regular departments: show HODs in that department
    final deptEmps = _employeesForSelectedDept;
    if (deptEmps.isEmpty) return [];

    final items = <_PickerItem>[];
    for (final e in deptEmps) {
      final label = e.id == widget.currentUser.id
          ? 'Self (${e.fullName})'
          : '${e.fullName} (${e.roleName})';
      items.add(_PickerItem(e.id, label));
    }
    return items;
  }

  @override
  void dispose() {
    _titleCtl.dispose();
    _descCtl.dispose();
    _projectRefCtl.dispose();
    _remarksCtl.dispose();
    for (final c in _checklistCtls) {
      c.dispose();
    }
    for (final f in _checklistFocusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _addChecklistItem() {
    setState(() {
      _checklistCtls.add(TextEditingController());
      _checklistFocusNodes.add(FocusNode());
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checklistFocusNodes.last.requestFocus();
    });
  }

  void _removeChecklistItem(int index) {
    if (_checklistCtls.length <= 1) return;
    setState(() {
      _checklistCtls[index].dispose();
      _checklistFocusNodes[index].dispose();
      _checklistCtls.removeAt(index);
      _checklistFocusNodes.removeAt(index);
    });
  }

  Future<void> _pickDate(bool isStart) async {
    final initial = isStart ? _startDate : _dueDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2024),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = picked;
          if (_dueDate.isBefore(_startDate)) _dueDate = _startDate;
        } else {
          _dueDate = picked;
        }
      });
    }
  }

  String _fmtDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }

  String _priorityToDb(String display) {
    switch (display) {
      case 'Low': return 'low';
      case 'Medium': return 'medium';
      case 'High': return 'high';
      case 'Critical': return 'critical';
      case 'Meetings & Appointments': return 'meetings_appointments';
      case 'Personal Task': return 'personal_task';
      case 'Clients': return 'clients';
      case 'Follow Ups': return 'follow_ups';
      default: return 'medium';
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_saving) return;
    if (_department == null || _department!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a department before creating a task'),
          backgroundColor: Color(0xFFD97706),
        ),
      );
      return;
    }

    setState(() => _saving = true);

    final checklist = _checklistCtls
        .map((c) => c.text.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    try {
      await _taskService.createTask(
        title: _titleCtl.text.trim(),
        description: _descCtl.text.trim().isEmpty ? null : _descCtl.text.trim(),
        department: _department ?? '',
        assignedTo: _assignToId,
        assignedBy: widget.currentUser.id,
        priority: _priorityToDb(_priority),
        visibility: _isMD && _isAssignToSelf && _isPrivate ? 'md_private' : 'organization',
        startDate: _startDate,
        dueDate: _dueDate,
        projectReference: _projectRefCtl.text.trim().isEmpty ? null : _projectRefCtl.text.trim(),
        remarks: _remarksCtl.text.trim().isEmpty ? null : _remarksCtl.text.trim(),
        checklist: checklist,
      );

      if (mounted) {
        Navigator.of(context).pop(true);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Task created successfully'),
            backgroundColor: AppColors.emerald700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      setState(() => _saving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to create task: $e'),
            backgroundColor: AppColors.red600,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final dialogWidth = screenWidth > 700 ? 640.0 : screenWidth * 0.92;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: Container(
        width: dialogWidth,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _dialogHeader(),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 20),
                      _field('Task Title', child: _textInput(_titleCtl, 'e.g. Finalize Tower C Structural Reinforcement Audit', required: true)),
                      const SizedBox(height: 16),
                      _field('Task Description', child: _textArea(_descCtl, 3)),
                      const SizedBox(height: 16),
                      _field('Department', child: _departmentField()),
                      const SizedBox(height: 16),
                      _field('Priority / Category', child: _selectField(
                        value: _priority,
                        icon: _priorityIcon(_priority),
                        iconColor: _priorityColor(_priority),
                        items: _priorityOptions,
                        onChanged: (v) => setState(() => _priority = v),
                      )),
                      if (_isMD && _isAssignToSelf) ...[
                        const SizedBox(height: 12),
                        InkWell(
                          onTap: () => setState(() => _isPrivate = !_isPrivate),
                          borderRadius: BorderRadius.circular(6),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: _isPrivate ? const Color(0xFFFEF2F2) : AppColors.slate50,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: _isPrivate ? AppColors.red200 : AppColors.slate300),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _isPrivate ? Icons.lock : Icons.lock_open_outlined,
                                  size: 15,
                                  color: _isPrivate ? AppColors.red600 : AppColors.slate500,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Private Task',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: _isPrivate ? AppColors.red800 : AppColors.slate700,
                                        ),
                                      ),
                                      Text(
                                        'Only visible to you',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: _isPrivate ? AppColors.red600 : AppColors.slate400,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  _isPrivate ? Icons.check_box : Icons.check_box_outline_blank,
                                  size: 18,
                                  color: _isPrivate ? AppColors.red600 : AppColors.slate400,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      _twoCol(
                        _field('Start Date', child: _datePicker(true)),
                        _field('Due Date', child: _datePicker(false)),
                      ),
                      const SizedBox(height: 16),
                      _field('Project Reference', child: _textInput(_projectRefCtl, '')),
                      const SizedBox(height: 16),
                      _field('Remarks', child: _textArea(_remarksCtl, 2)),
                      const SizedBox(height: 20),
                      _checklistSection(),
                      const SizedBox(height: 24),
                      _actionButtons(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dialogHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 20, 16, 16),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.slate200)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.blue50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Icon(Icons.assignment_add, size: 20, color: AppColors.blue700),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Create & Assign Task', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.slate900)),
                SizedBox(height: 2),
                Text('Fill in the details to create a new task', style: TextStyle(fontSize: 12, color: AppColors.slate500)),
              ],
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close, size: 20, color: AppColors.slate500),
            style: IconButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
          ),
        ],
      ),
    );
  }

  Widget _field(String label, {required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700)),
        const SizedBox(height: 6),
        child,
      ],
    );
  }

  Widget _twoCol(Widget left, Widget right) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 440) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Expanded(child: left), const SizedBox(width: 14), Expanded(child: right)],
          );
        }
        return Column(children: [left, const SizedBox(height: 16), right]);
      },
    );
  }

  Widget _textInput(TextEditingController ctl, String hint, {bool required = false}) {
    return TextFormField(
      controller: ctl,
      validator: required ? (v) => (v == null || v.trim().isEmpty) ? 'Required' : null : null,
      style: const TextStyle(fontSize: 13, color: AppColors.slate900),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 13, color: AppColors.slate400),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
    );
  }

  Widget _textArea(TextEditingController ctl, int rows) {
    return TextFormField(
      controller: ctl,
      maxLines: rows,
      style: const TextStyle(fontSize: 13, color: AppColors.slate900),
      decoration: const InputDecoration(contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10)),
    );
  }

  // ── Custom Select Field (PopupMenuButton) ──────────────

  Widget _selectField({
    required String value,
    required IconData icon,
    Color? iconColor,
    required List<String> items,
    required ValueChanged<String> onChanged,
  }) {
    return PopupMenuButton<String>(
      onSelected: onChanged,
      offset: const Offset(0, 42),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      elevation: 4,
      itemBuilder: (_) => items.map((item) {
        final selected = item == value;
        return PopupMenuItem<String>(
          value: item,
          height: 40,
          child: Row(
            children: [
              if (selected)
                const Icon(Icons.check, size: 14, color: AppColors.blue700)
              else
                const SizedBox(width: 14),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  item,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    color: selected ? AppColors.blue700 : AppColors.slate700,
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.slate300),
        ),
        child: Row(
          children: [
            Icon(icon, size: 15, color: iconColor ?? AppColors.slate500),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                value,
                style: const TextStyle(fontSize: 13, color: AppColors.slate900),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.unfold_more, size: 16, color: AppColors.slate400),
          ],
        ),
      ),
    );
  }

  Widget _departmentField() {
    if (_loadingData) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.slate300),
        ),
        child: const Row(
          children: [
            SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.5)),
            SizedBox(width: 8),
            Text('Loading...', style: TextStyle(fontSize: 13, color: AppColors.slate400)),
          ],
        ),
      );
    }

    final deptNames = _departmentNames;
    final isExec = _isMD || widget.currentUser.isGM;
    return PopupMenuButton<String>(
      onSelected: (v) {
        if (v == '__add__') {
          _showAddDepartmentDialog();
        } else {
          _onDepartmentChanged(v);
        }
      },
      offset: const Offset(0, 42),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      elevation: 4,
      itemBuilder: (_) {
        final items = <PopupMenuEntry<String>>[];

        // MD & GM options at the top — only for MD/GM users
        if (isExec) {
          for (final exec in ['Managing Director', 'General Manager']) {
            final selected = exec == _department;
            items.add(PopupMenuItem<String>(
              value: exec,
              height: 40,
              child: Row(
                children: [
                  if (selected)
                    const Icon(Icons.check, size: 14, color: AppColors.blue700)
                  else
                    const SizedBox(width: 14),
                  const SizedBox(width: 8),
                  Icon(
                    exec == 'Managing Director' ? Icons.shield_outlined : Icons.military_tech_outlined,
                    size: 14,
                    color: selected ? AppColors.blue700 : AppColors.slate500,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      exec,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                        color: selected ? AppColors.blue700 : AppColors.slate800,
                      ),
                    ),
                  ),
                ],
              ),
            ));
          }
          items.add(const PopupMenuDivider(height: 8));
        }

        for (final name in deptNames) {
          final selected = name == _department;
          items.add(PopupMenuItem<String>(
            value: name,
            height: 40,
            child: Row(
              children: [
                if (selected)
                  const Icon(Icons.check, size: 14, color: AppColors.blue700)
                else
                  const SizedBox(width: 14),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    name,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected ? AppColors.blue700 : AppColors.slate700,
                    ),
                  ),
                ),
              ],
            ),
          ));
        }
        if (isExec) {
          items.add(const PopupMenuDivider(height: 8));
          items.add(PopupMenuItem<String>(
            value: '__add__',
            height: 38,
            child: Row(
              children: [
                const Icon(Icons.add_circle_outline, size: 14, color: AppColors.blue700),
                const SizedBox(width: 8),
                Text(
                  'Add Department',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.blue700),
                ),
              ],
            ),
          ));
        }
        return items;
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.slate300),
        ),
        child: Row(
          children: [
            const Icon(Icons.business_outlined, size: 15, color: AppColors.slate500),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _department ?? 'Select department',
                style: TextStyle(
                  fontSize: 13,
                  color: _department != null ? AppColors.slate900 : AppColors.slate400,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.unfold_more, size: 16, color: AppColors.slate400),
          ],
        ),
      ),
    );
  }

  Widget _assignToField() {
    if (_loadingData) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.slate300),
        ),
        child: const Row(
          children: [
            SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.5)),
            SizedBox(width: 8),
            Text('Loading...', style: TextStyle(fontSize: 13, color: AppColors.slate400)),
          ],
        ),
      );
    }

    final options = _assignOptions;
    final isLocked = _department == 'Managing Director' || _department == 'General Manager';
    final isEmpty = options.isEmpty;

    if (isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFFFDE68A)),
        ),
        child: const Row(
          children: [
            Icon(Icons.info_outline, size: 15, color: Color(0xFFD97706)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'No active members in this department yet',
                style: TextStyle(fontSize: 13, color: Color(0xFF92400E)),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    if (isLocked && options.length == 1) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFF0F4FF),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0xFFBFDBFE)),
        ),
        child: Row(
          children: [
            const Icon(Icons.person_outline, size: 15, color: AppColors.blue700),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                options.first.label,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.blue800),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.lock_outline, size: 14, color: AppColors.blue300),
          ],
        ),
      );
    }

    return PopupMenuButton<String>(
      onSelected: (id) {
        final match = options.firstWhere((o) => o.id == id);
        setState(() {
          _assignToId = id;
          _assignToLabel = match.label;
          if (!_priorityOptions.contains(_priority)) {
            _priority = 'Medium';
          }
        });
      },
      offset: const Offset(0, 42),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      elevation: 4,
      itemBuilder: (_) => options.map((opt) {
        final selected = opt.id == _assignToId;
        return PopupMenuItem<String>(
          value: opt.id,
          height: 40,
          child: Row(
            children: [
              if (selected)
                const Icon(Icons.check, size: 14, color: AppColors.blue700)
              else
                const SizedBox(width: 14),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  opt.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    color: selected ? AppColors.blue700 : AppColors.slate700,
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.slate300),
        ),
        child: Row(
          children: [
            const Icon(Icons.person_outline, size: 15, color: AppColors.slate500),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                _assignToLabel,
                style: const TextStyle(fontSize: 13, color: AppColors.slate900),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.unfold_more, size: 16, color: AppColors.slate400),
          ],
        ),
      ),
    );
  }

  IconData _priorityIcon(String priority) {
    switch (priority) {
      case 'Low': return Icons.arrow_downward;
      case 'Medium': return Icons.remove;
      case 'High': return Icons.arrow_upward;
      case 'Critical': return Icons.priority_high;
      case 'Meetings & Appointments': return Icons.event;
      case 'Personal Task': return Icons.task_alt;
      case 'Clients': return Icons.people;
      case 'Follow Ups': return Icons.replay;
      default: return Icons.flag_outlined;
    }
  }

  Color _priorityColor(String priority) {
    switch (priority) {
      case 'Low': return AppColors.emerald700;
      case 'Medium': return const Color(0xFFB45309);
      case 'High': return AppColors.red600;
      case 'Critical': return const Color(0xFF991B1B);
      case 'Meetings & Appointments': return AppColors.blue700;
      case 'Personal Task': return const Color(0xFF7C3AED);
      case 'Clients': return AppColors.slate900;
      case 'Follow Ups': return AppColors.red600;
      default: return AppColors.slate500;
    }
  }

  Widget _datePicker(bool isStart) {
    return InkWell(
      onTap: () => _pickDate(isStart),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.slate300),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_outlined, size: 14, color: AppColors.slate500),
            const SizedBox(width: 8),
            Text(_fmtDate(isStart ? _startDate : _dueDate), style: const TextStyle(fontSize: 13, color: AppColors.slate900)),
            const Spacer(),
            const Icon(Icons.unfold_more, size: 16, color: AppColors.slate400),
          ],
        ),
      ),
    );
  }

  // ── Checklist ──────────────────────────

  Widget _checklistSection() {
    final nonEmptyCount = _checklistCtls.where((c) => c.text.trim().isNotEmpty).length;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.checklist_outlined, size: 16, color: AppColors.slate600),
              const SizedBox(width: 6),
              const Text('Task Checklist', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.slate800)),
              const SizedBox(width: 8),
              if (nonEmptyCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(color: AppColors.blue100, borderRadius: BorderRadius.circular(10)),
                  child: Text('$nonEmptyCount', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.blue700)),
                ),
              const Spacer(),
              SizedBox(
                height: 28,
                child: TextButton.icon(
                  onPressed: _addChecklistItem,
                  icon: const Icon(Icons.add, size: 14),
                  label: const Text('Add Item'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...List.generate(_checklistCtls.length, (i) => _checklistRow(i)),
        ],
      ),
    );
  }

  Widget _checklistRow(int index) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.slate300),
            ),
            child: Text(
              '${index + 1}',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, fontFamily: 'monospace', color: AppColors.slate600),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextFormField(
              controller: _checklistCtls[index],
              focusNode: _checklistFocusNodes[index],
              style: const TextStyle(fontSize: 13, color: AppColors.slate900),
              decoration: InputDecoration(
                hintText: index == 0 ? 'e.g. Review structural drawings' : 'Next checklist item...',
                hintStyle: const TextStyle(fontSize: 12, color: AppColors.slate400),
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                filled: true,
                fillColor: Colors.white,
              ),
              inputFormatters: [LengthLimitingTextInputFormatter(200)],
              onChanged: (_) => setState(() {}),
              onFieldSubmitted: (_) {
                if (index == _checklistCtls.length - 1) {
                  _addChecklistItem();
                } else {
                  _checklistFocusNodes[index + 1].requestFocus();
                }
              },
            ),
          ),
          const SizedBox(width: 4),
          if (_checklistCtls.length > 1)
            SizedBox(
              width: 28,
              height: 28,
              child: IconButton(
                onPressed: () => _removeChecklistItem(index),
                icon: const Icon(Icons.close, size: 14, color: AppColors.slate400),
                padding: EdgeInsets.zero,
                style: IconButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4))),
              ),
            ),
        ],
      ),
    );
  }

  Widget _actionButtons() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        SizedBox(
          height: 38,
          child: OutlinedButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
            child: const Text('Cancel'),
          ),
        ),
        const SizedBox(width: 10),
        SizedBox(
          height: 38,
          child: ElevatedButton.icon(
            onPressed: _saving ? null : _submit,
            icon: _saving
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.send_outlined, size: 14),
            label: Text(_saving ? 'Creating...' : 'Create & Notify Assignee'),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }
}

class _PickerItem {
  final String id;
  final String label;
  _PickerItem(this.id, this.label);
}
