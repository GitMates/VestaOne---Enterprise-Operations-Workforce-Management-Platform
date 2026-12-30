import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../backend/department_service.dart';
import '../../backend/query_service.dart';
import '../../models/employee_model.dart';
import '../../models/query_model.dart';
import '../../theme/app_theme.dart';

const _amber700 = Color(0xFFB45309);

/// Asks for an answer and resolves the query. Returns true once it is saved.
Future<bool> showAnswerQueryDialog(BuildContext context, QueryModel query, {bool closing = false}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _AnswerQueryDialog(query: query, closing: closing),
    ) ??
    false;

class _AnswerQueryDialog extends StatefulWidget {
  final QueryModel query;

  /// The raiser closing their own query rather than someone answering it.
  final bool closing;

  const _AnswerQueryDialog({required this.query, required this.closing});

  @override
  State<_AnswerQueryDialog> createState() => _AnswerQueryDialogState();
}

class _AnswerQueryDialogState extends State<_AnswerQueryDialog> {
  final _formKey = GlobalKey<FormState>();
  final _answerCtrl = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _answerCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await QueryService().resolveQuery(widget.query.id, _answerCtrl.text.trim());
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = e is PostgrestException ? e.message : '$e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      title: Text(
        widget.closing ? 'Close Query' : 'Answer Query',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.slate900),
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
                '${widget.query.raisedByName ?? 'Someone'} asked: ${widget.query.reason}',
                style: const TextStyle(fontSize: 12, color: AppColors.slate600, height: 1.4),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _answerCtrl,
                autofocus: true,
                minLines: 3,
                maxLines: 5,
                maxLength: 1000,
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: widget.closing ? 'Why is this no longer needed?' : 'Write your answer or what you have done',
                ),
                validator: (v) => (v == null || v.trim().isEmpty) ? 'Please write an answer' : null,
              ),
              if (_error != null) Text(_error!, style: const TextStyle(fontSize: 12, color: AppColors.red600)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        ElevatedButton(
          onPressed: _saving ? null : _submit,
          child: Text(widget.closing ? 'Close Query' : 'Send Answer'),
        ),
      ],
    );
  }
}

class QueryCard extends StatelessWidget {
  final QueryModel query;
  final EmployeeModel user;
  final String? userGroup;
  final VoidCallback onAnswered;

  /// Shows which task the query is about, for use outside the task itself.
  final bool showTask;

  const QueryCard({
    super.key,
    required this.query,
    required this.user,
    required this.userGroup,
    required this.onAnswered,
    this.showTask = false,
  });

  @override
  Widget build(BuildContext context) {
    final isOpen = query.isOpen;
    final canAnswer = query.isFor(user.id, userGroup) || user.isMD;
    final canClose = query.raisedBy == user.id;
    final description = query.taskDescription;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isOpen ? const Color(0xFFFFFBEB) : AppColors.slate50,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: isOpen ? const Color(0xFFFDE68A) : AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(isOpen ? Icons.help_outline : Icons.check_circle_outline, size: 14, color: isOpen ? _amber700 : AppColors.emerald700),
              const SizedBox(width: 6),
              Text(query.queryCode, style: const TextStyle(fontSize: 11, fontFamily: 'monospace', fontWeight: FontWeight.w600, color: AppColors.slate700)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: isOpen ? const Color(0xFFFDE68A) : AppColors.emerald50,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Text(
                  isOpen ? 'OPEN' : 'ANSWERED',
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: isOpen ? _amber700 : AppColors.emerald700),
                ),
              ),
              const Spacer(),
              if (isOpen && (canAnswer || canClose))
                SizedBox(
                  height: 24,
                  child: TextButton(
                    onPressed: () async {
                      if (await showAnswerQueryDialog(context, query, closing: !canAnswer)) onAnswered();
                    },
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                    ),
                    child: Text(canAnswer ? 'Answer' : 'Close'),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (showTask) ...[
            Text(
              '${query.taskCode ?? ''} ${query.taskTitle ?? 'Task'}'.trim(),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.slate900),
            ),
            if (description != null && description.isNotEmpty)
              Text(description, style: const TextStyle(fontSize: 11, color: AppColors.slate500), maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 4),
          ],
          if (query.assignedToDepartment != null)
            Text(
              'Depends on: ${query.assignedToDepartment}${query.assignedToName != null ? ' (${query.assignedToName})' : ''}',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.blue800),
            ),
          const SizedBox(height: 2),
          Text(query.reason, style: TextStyle(fontSize: 12, color: isOpen ? const Color(0xFF92400E) : AppColors.slate600, fontStyle: FontStyle.italic)),
          const SizedBox(height: 4),
          Text(
            'Raised by ${query.raisedByName ?? 'Unknown'}${showTask && query.taskDepartment != null ? ' · ${query.taskDepartment}' : ''}',
            style: const TextStyle(fontSize: 10, color: AppColors.slate500),
          ),
          if (query.isResolved) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.emerald50,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: AppColors.emerald200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Answered by ${query.resolvedByName ?? query.assignedToName ?? 'Unknown'}',
                    style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.emerald700),
                  ),
                  if (query.resolution != null && query.resolution!.isNotEmpty)
                    Text(query.resolution!, style: const TextStyle(fontSize: 12, color: AppColors.slate900, height: 1.4)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Top bar icon with the number of queries waiting for this user to answer.
class QueryInboxButton extends StatefulWidget {
  final EmployeeModel user;

  /// Called after a query is answered from the panel.
  final VoidCallback? onAnswered;

  const QueryInboxButton({super.key, required this.user, this.onAnswered});

  @override
  State<QueryInboxButton> createState() => _QueryInboxButtonState();
}

class _QueryInboxButtonState extends State<QueryInboxButton> {
  final _queryService = QueryService();
  // A notifier because the open panel lives in its own route.
  final _queries = ValueNotifier<List<QueryModel>?>(null);
  String? _group;
  bool _groupLoaded = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(seconds: 15), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _queries.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      if (!_groupLoaded) {
        _group = widget.user.executiveGroup;
        if (_group == null && widget.user.departmentId != null) {
          final departments = await DepartmentService().getActiveDepartments();
          _group = departments.where((d) => d.id == widget.user.departmentId).firstOrNull?.name;
        }
        _groupLoaded = true;
      }
      final queries = await _queryService.getRecentQueries();
      if (mounted) _queries.value = queries;
    } catch (_) {
      // Retried by the timer.
    }
  }

  List<QueryModel> _forMe(List<QueryModel> all) =>
      all.where((q) => q.isOpen && q.isFor(widget.user.id, _group)).toList();

  List<QueryModel> _fromMyTeam(List<QueryModel> all) => all
      .where((q) =>
          q.raisedBy == widget.user.id ||
          q.taskAssignedTo == widget.user.id ||
          (_group != null && q.taskDepartment == _group))
      .toList();

  void _openPanel() {
    _load();
    final box = context.findRenderObject() as RenderBox;
    final offset = box.localToGlobal(Offset.zero);
    showDialog(
      context: context,
      barrierColor: Colors.transparent,
      builder: (ctx) {
        final screen = MediaQuery.of(ctx).size;
        final width = screen.width < 440 ? screen.width - 24 : 420.0;
        return Stack(
          children: [
            Positioned(
              top: offset.dy + box.size.height + 8,
              right: (screen.width - offset.dx - box.size.width).clamp(12.0, screen.width - width - 12),
              child: Material(
                elevation: 8,
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                shadowColor: Colors.black26,
                clipBehavior: Clip.antiAlias,
                child: SizedBox(
                  width: width,
                  height: (screen.height - offset.dy - box.size.height - 24).clamp(200.0, 500.0),
                  child: ValueListenableBuilder(
                    valueListenable: _queries,
                    builder: (_, queries, _) => _panel(queries),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _panel(List<QueryModel>? all) {
    if (all == null) return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    final forMe = _forMe(all);
    final fromTeam = _fromMyTeam(all);
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          TabBar(
            labelStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            tabs: [
              Tab(text: 'To Answer (${forMe.length})'),
              Tab(text: 'Raised by My Team (${fromTeam.length})'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _list(forMe, 'No queries waiting for you'),
                _list(fromTeam, 'No recent queries on your tasks'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(List<QueryModel> queries, String emptyText) {
    if (queries.isEmpty) {
      return Center(child: Text(emptyText, style: const TextStyle(fontSize: 13, color: AppColors.slate500)));
    }
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        for (final q in queries)
          QueryCard(
            key: ValueKey(q.id),
            query: q,
            user: widget.user,
            userGroup: _group,
            showTask: true,
            onAnswered: () {
              if (!mounted) return;
              _load();
              widget.onAnswered?.call();
            },
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder(
      valueListenable: _queries,
      builder: (context, queries, _) {
        final count = _forMe(queries ?? const []).length;
        final active = count > 0;
        return Tooltip(
          message: 'Queries',
          child: InkWell(
            onTap: _openPanel,
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: active ? AppColors.red200 : AppColors.slate200),
                color: active ? AppColors.red50 : Colors.transparent,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.contact_support_outlined, size: 15, color: active ? AppColors.red600 : AppColors.slate500),
                  const SizedBox(width: 6),
                  Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      fontFamily: 'monospace',
                      color: active ? AppColors.red600 : AppColors.slate700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
