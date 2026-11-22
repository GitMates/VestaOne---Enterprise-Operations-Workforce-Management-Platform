import 'dart:math';

import 'package:flutter/material.dart';

import '../../backend/employee_service.dart';
import '../../backend/org_settings_service.dart';
import '../../backend/supabase_client.dart';
import '../../models/employee_model.dart';
import '../../models/org_settings_model.dart';
import '../../theme/app_theme.dart';

class SettingsView extends StatefulWidget {
  const SettingsView({super.key});

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  final _orgSettingsService = OrgSettingsService();
  final _employeeService = EmployeeService();
  final _secretCodeCtl = TextEditingController();

  // GM Account
  final _gmNameCtl = TextEditingController();
  final _gmEmailCtl = TextEditingController();
  final _gmPasswordCtl = TextEditingController();
  bool _savingGm = false;
  EmployeeModel? _gmUser;
  bool _gmShowPassword = false;
  bool _gmEditing = false;

  bool _loading = true;
  bool _savingCode = false;
  bool _savingSchedule = false;
  String? _successMsg;
  String? _errorMsg;
  OrgSettingsModel? _settings;

  // R&R Schedule
  String _rrCutoffHour = '06';
  String _rrCutoffMinute = '00';
  String _rrCutoffPeriod = 'PM';
  bool _requireHodReview = false;

  // Attendance
  String _workStartHour = '09';
  String _workStartMinute = '00';
  String _workStartPeriod = 'AM';
  String _workEndHour = '06';
  String _workEndMinute = '00';
  String _workEndPeriod = 'PM';
  String _weeklyOff = 'Sunday';

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _secretCodeCtl.dispose();
    _gmNameCtl.dispose();
    _gmEmailCtl.dispose();
    _gmPasswordCtl.dispose();
    super.dispose();
  }

  void _parseTime(String timeStr, void Function(String h, String m, String p) setter) {
    final parts = timeStr.trim().split(' ');
    if (parts.length == 2) {
      final hm = parts[0].split(':');
      if (hm.length == 2) {
        setter(hm[0].padLeft(2, '0'), hm[1].padLeft(2, '0'), parts[1].toUpperCase());
      }
    }
  }

  String _formatTime(String hour, String minute, String period) {
    return '$hour:$minute $period';
  }

  Future<void> _loadSettings() async {
    setState(() {
      _loading = true;
      _errorMsg = null;
    });
    try {
      final results = await Future.wait([
        _orgSettingsService.getSettings(),
        _employeeService.getAllEmployees(),
      ]);
      final settings = results[0] as OrgSettingsModel?;
      final allUsers = results[1] as List<EmployeeModel>;
      final gm = allUsers.where((e) => e.isGM).toList();
      if (mounted) {
        _gmUser = gm.isNotEmpty ? gm.first : null;
        if (_gmUser != null) {
          _gmNameCtl.text = _gmUser!.fullName;
          _gmEmailCtl.text = _gmUser!.email;
          _gmPasswordCtl.text = '';
        }
      }
      if (settings != null && mounted) {
        setState(() {
          _settings = settings;
          _secretCodeCtl.text = settings.orgSecretCode;
          _requireHodReview = settings.rrRequireHodReview;
          _weeklyOff = settings.weeklyOff;

          _parseTime(settings.rrDailyCutoff, (h, m, p) {
            _rrCutoffHour = h;
            _rrCutoffMinute = m;
            _rrCutoffPeriod = p;
          });
          _parseTime(settings.workStartTime, (h, m, p) {
            _workStartHour = h;
            _workStartMinute = m;
            _workStartPeriod = p;
          });
          _parseTime(settings.workEndTime, (h, m, p) {
            _workEndHour = h;
            _workEndMinute = m;
            _workEndPeriod = p;
          });
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMsg = 'Failed to load settings: $e');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _saveSecretCode() async {
    final newCode = _secretCodeCtl.text.trim().toUpperCase();
    if (newCode.isEmpty) {
      setState(() => _errorMsg = 'Secret code cannot be empty.');
      return;
    }
    if (newCode == _settings?.orgSecretCode) {
      setState(() => _errorMsg = 'Secret code is unchanged.');
      return;
    }

    setState(() {
      _savingCode = true;
      _errorMsg = null;
      _successMsg = null;
    });

    try {
      await _orgSettingsService.updateSecretCode(newCode);
      await _loadSettings();
      if (mounted) {
        setState(() {
          _successMsg =
              'Secret code updated. All non-MD users will be signed out and must re-login with the new code.';
        });
        Future.delayed(const Duration(seconds: 5), () {
          if (mounted) setState(() => _successMsg = null);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMsg = 'Failed to update secret code: $e');
      }
    } finally {
      if (mounted) setState(() => _savingCode = false);
    }
  }

  Future<void> _saveGmAccount() async {
    final name = _gmNameCtl.text.trim();
    final email = _gmEmailCtl.text.trim();
    final password = _gmPasswordCtl.text;

    if (name.isEmpty || email.isEmpty) {
      setState(() => _errorMsg = 'GM name and email are required.');
      return;
    }
    if (!email.contains('@')) {
      setState(() => _errorMsg = 'Enter a valid email for GM.');
      return;
    }

    setState(() {
      _savingGm = true;
      _errorMsg = null;
      _successMsg = null;
    });

    try {
      if (_gmUser == null) {
        if (password.isEmpty || password.length < 6) {
          setState(() {
            _errorMsg = 'Password must be at least 6 characters to create the GM account.';
            _savingGm = false;
          });
          return;
        }
        final mdRefreshToken = supabase.auth.currentSession?.refreshToken;
        final authResponse = await supabase.auth.signUp(
          email: email,
          password: password,
        );
        if (authResponse.user == null) {
          if (mdRefreshToken != null) {
            await supabase.auth.setSession(mdRefreshToken);
          }
          throw Exception('Failed to create GM auth account.');
        }
        final gmUserId = authResponse.user!.id;
        // Insert profile while still in the new GM session (passes RLS)
        try {
          final employeeCode = await supabase.rpc('generate_employee_code') as String;
          await supabase.from('profiles').insert({
            'id': gmUserId,
            'employee_code': employeeCode,
            'full_name': name,
            'email': email,
            'role_id': 'gm',
            'status': 'active',
          });
        } finally {
          // Always restore MD session
          if (mdRefreshToken != null) {
            await supabase.auth.setSession(mdRefreshToken);
          }
        }
        await _loadSettings();
        if (mounted) {
          setState(() {
            _successMsg = 'General Manager account created. They can now log in.';
            _gmPasswordCtl.clear();
          });
        }
      } else {
        final updates = <String, dynamic>{'full_name': name};
        final bool emailChanged = email != _gmUser!.email;
        final bool passwordChanged = password.isNotEmpty;

        if (emailChanged) updates['email'] = email;
        await _employeeService.updateEmployee(_gmUser!.id, updates);

        if (emailChanged || passwordChanged) {
          final rpcParams = <String, dynamic>{'target_user_id': _gmUser!.id};
          if (emailChanged) rpcParams['new_email'] = email;
          if (passwordChanged) {
            if (password.length < 6) {
              setState(() {
                _errorMsg = 'Password must be at least 6 characters.';
                _savingGm = false;
              });
              return;
            }
            rpcParams['new_password'] = password;
          }
          await supabase.rpc('admin_update_user', params: rpcParams);
        }

        await _loadSettings();
        if (mounted) {
          setState(() {
            _successMsg = 'GM account updated successfully.';
            _gmPasswordCtl.clear();
          });
        }
      }
      Future.delayed(const Duration(seconds: 5), () {
        if (mounted) setState(() => _successMsg = null);
      });
    } catch (e) {
      if (mounted) setState(() => _errorMsg = 'Failed to save GM account: $e');
    } finally {
      if (mounted) setState(() => _savingGm = false);
    }
  }

  Future<void> _saveScheduleSettings() async {
    setState(() {
      _savingSchedule = true;
      _errorMsg = null;
      _successMsg = null;
    });

    try {
      await _orgSettingsService.updateSettings({
        'rr_daily_cutoff': _formatTime(_rrCutoffHour, _rrCutoffMinute, _rrCutoffPeriod),
        'rr_require_hod_review': _requireHodReview,
        'work_start_time': _formatTime(_workStartHour, _workStartMinute, _workStartPeriod),
        'work_end_time': _formatTime(_workEndHour, _workEndMinute, _workEndPeriod),
        'weekly_off': _weeklyOff,
      });
      await _loadSettings();
      if (mounted) {
        setState(() => _successMsg = 'Schedule settings saved successfully.');
        Future.delayed(const Duration(seconds: 4), () {
          if (mounted) setState(() => _successMsg = null);
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _errorMsg = 'Failed to save schedule settings: $e');
      }
    } finally {
      if (mounted) setState(() => _savingSchedule = false);
    }
  }

  void _generateKey() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rng = Random();
    final suffix = List.generate(4, (_) => chars[rng.nextInt(chars.length)]).join();
    setState(() {
      _secretCodeCtl.text = 'VESTA-$suffix';
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(48),
          child: CircularProgressIndicator(),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 960),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _header(),
            const SizedBox(height: 24),
            if (_errorMsg != null) ...[
              _banner(_errorMsg!, isError: true),
              const SizedBox(height: 16),
            ],
            if (_successMsg != null) ...[
              _banner(_successMsg!, isError: false),
              const SizedBox(height: 16),
            ],
            _secretCodeSection(),
            const SizedBox(height: 24),
            _gmAccountSection(),
            const SizedBox(height: 24),
            _scheduleSection(),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Application Settings',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AppColors.slate900,
            letterSpacing: -0.3,
          ),
        ),
        SizedBox(height: 4),
        Text(
          'Organization access key, R&R schedule cutoff, and attendance timing (IST)',
          style: TextStyle(fontSize: 13, color: AppColors.slate600),
        ),
      ],
    );
  }

  Widget _banner(String text, {required bool isError}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isError ? AppColors.red50 : AppColors.emerald50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: isError ? AppColors.red200 : AppColors.emerald200),
      ),
      child: Row(
        children: [
          Icon(
            isError ? Icons.error_outline : Icons.check_circle_outline,
            size: 18,
            color: isError ? AppColors.red600 : AppColors.emerald700,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                color: isError ? AppColors.red800 : AppColors.emerald700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Secret Code Section ──────────────────────────────

  Widget _secretCodeSection() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              decoration: const BoxDecoration(
                color: AppColors.blue700,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(8),
                  bottomLeft: Radius.circular(8),
                ),
              ),
            ),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppColors.blue50.withAlpha(51), Colors.white],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.vpn_key, size: 18, color: AppColors.blue700),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Organization Secret Code (Access Key)',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: AppColors.slate900,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          decoration: BoxDecoration(
                            color: AppColors.blue100,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.blue300.withAlpha(128)),
                          ),
                          child: const Text(
                            'MD Exclusive Authority',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppColors.blue800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Required by non-MD personnel (General Manager, Department Heads, Site Engineers, and Staff) to log into VestaOne. '
                      'Only the Managing Director (MD) has permission to view, rotate, or modify this organization secret key.',
                      style: TextStyle(fontSize: 12, color: AppColors.slate600, height: 1.5),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.slate50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.slate200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Active Secret Code',
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700),
                          ),
                          const SizedBox(height: 8),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 480),
                            child: Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _secretCodeCtl,
                                    textCapitalization: TextCapitalization.characters,
                                    style: const TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 2,
                                      color: AppColors.slate900,
                                    ),
                                    decoration: const InputDecoration(
                                      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                      prefixIcon: Padding(
                                        padding: EdgeInsets.only(left: 12, right: 8),
                                        child: Icon(Icons.vpn_key, size: 16, color: AppColors.slate400),
                                      ),
                                      prefixIconConstraints: BoxConstraints(minWidth: 40),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  height: 42,
                                  child: OutlinedButton(
                                    onPressed: _generateKey,
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(horizontal: 14),
                                      textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                                    ),
                                    child: const Text('Generate'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _settings != null
                                      ? 'Last updated: ${_formatDate(_settings!.updatedAt)}'
                                      : '',
                                  style: const TextStyle(fontSize: 11, color: AppColors.slate500),
                                ),
                              ),
                              SizedBox(
                                height: 36,
                                child: ElevatedButton.icon(
                                  onPressed: _savingCode ? null : _saveSecretCode,
                                  icon: _savingCode
                                      ? const SizedBox(
                                          width: 14, height: 14,
                                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                        )
                                      : const Icon(Icons.save_outlined, size: 14),
                                  label: Text(_savingCode ? 'Saving...' : 'Save Code'),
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
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: const Color(0xFFFDE68A)),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.warning_amber, size: 16, color: Color(0xFFB45309)),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Changing the secret code will immediately sign out all non-MD users. They must re-login with the new code.',
                              style: TextStyle(fontSize: 11, color: Color(0xFF92400E)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── GM Account Section ──────────────────────────────

  Widget _gmAccountSection() {
    final isNew = _gmUser == null;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              decoration: const BoxDecoration(
                color: Color(0xFF4338CA),
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(8),
                  bottomLeft: Radius.circular(8),
                ),
              ),
            ),
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [const Color(0xFFEEF2FF).withAlpha(80), Colors.white],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.military_tech_outlined, size: 18, color: Color(0xFF4338CA)),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'General Manager Account',
                            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.slate900),
                          ),
                        ),
                        if (_gmUser != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.emerald50,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: AppColors.emerald200),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check_circle, size: 12, color: AppColors.emerald700),
                                const SizedBox(width: 4),
                                Text(
                                  _gmUser!.isActive ? 'Active' : _gmUser!.isPending ? 'Pending' : 'Inactive',
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.emerald700),
                                ),
                              ],
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF3C7),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: const Color(0xFFFDE68A)),
                            ),
                            child: const Text(
                              'Not Created',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFFB45309)),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isNew
                          ? 'Create the General Manager account. Only one GM can exist in the organization.'
                          : 'Update the GM credentials. Changes reflect across all modules including User Management.',
                      style: const TextStyle(fontSize: 12, color: AppColors.slate600, height: 1.5),
                    ),
                    const SizedBox(height: 20),
                    if (!isNew && !_gmEditing)
                      _gmReadOnlyView()
                    else
                      _gmFormView(isNew: isNew),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gmReadOnlyView() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFFEEF2FF),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Center(
              child: Text(
                _gmUser!.initials,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF4338CA)),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _gmUser!.fullName,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.slate900),
                ),
                const SizedBox(height: 2),
                Text(
                  _gmUser!.email,
                  style: const TextStyle(fontSize: 12, color: AppColors.slate500),
                ),
              ],
            ),
          ),
          Text(
            _gmUser!.employeeCode,
            style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: AppColors.slate400),
          ),
          const SizedBox(width: 12),
          InkWell(
            onTap: () => setState(() => _gmEditing = true),
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.slate200),
              ),
              child: const Icon(Icons.edit_outlined, size: 16, color: Color(0xFF4338CA)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _gmFormView({required bool isNew}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!isNew) ...[
            Row(
              children: [
                const Icon(Icons.edit_outlined, size: 14, color: Color(0xFF4338CA)),
                const SizedBox(width: 6),
                const Text('Edit GM Details', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF4338CA))),
                const Spacer(),
                InkWell(
                  onTap: () {
                    _gmNameCtl.text = _gmUser!.fullName;
                    _gmEmailCtl.text = _gmUser!.email;
                    setState(() => _gmEditing = false);
                  },
                  borderRadius: BorderRadius.circular(4),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(Icons.close, size: 16, color: AppColors.slate400),
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
          ],
          const Text('Full Name', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700)),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: TextFormField(
              controller: _gmNameCtl,
              textCapitalization: TextCapitalization.words,
              style: const TextStyle(fontSize: 13),
              decoration: const InputDecoration(
                hintText: 'e.g. Arvind Kumar',
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text('Email', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700)),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: TextFormField(
              controller: _gmEmailCtl,
              keyboardType: TextInputType.emailAddress,
              style: const TextStyle(fontSize: 13),
              decoration: const InputDecoration(
                hintText: 'e.g. gm@vesta.in',
                contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            isNew ? 'Password' : 'New Password',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.slate700),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: TextFormField(
              controller: _gmPasswordCtl,
              obscureText: !_gmShowPassword,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: isNew ? 'Minimum 6 characters' : 'Leave empty to keep current',
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                suffixIcon: IconButton(
                  icon: Icon(
                    _gmShowPassword ? Icons.visibility_off : Icons.visibility,
                    size: 18,
                    color: AppColors.slate500,
                  ),
                  onPressed: () => setState(() => _gmShowPassword = !_gmShowPassword),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 36,
            child: ElevatedButton.icon(
              onPressed: _savingGm ? null : () async {
                await _saveGmAccount();
                if (mounted && !isNew) setState(() => _gmEditing = false);
              },
              icon: _savingGm
                  ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Icon(isNew ? Icons.person_add : Icons.save_outlined, size: 14),
              label: Text(_savingGm ? 'Saving...' : isNew ? 'Create GM Account' : 'Update GM Details'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4338CA),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── R&R Schedule + Attendance ──────────────────────────

  Widget _scheduleSection() {
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 540;
            final cards = [_rrScheduleCard(), _attendanceCard()];
            if (isWide) {
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: cards[0]),
                  const SizedBox(width: 16),
                  Expanded(child: cards[1]),
                ],
              );
            }
            return Column(
              children: [cards[0], const SizedBox(height: 16), cards[1]],
            );
          },
        ),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: SizedBox(
            height: 40,
            child: ElevatedButton.icon(
              onPressed: _savingSchedule ? null : _saveScheduleSettings,
              icon: _savingSchedule
                  ? const SizedBox(
                      width: 14, height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.save_outlined, size: 16),
              label: Text(_savingSchedule ? 'Saving...' : 'Save Schedule Settings'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _ruleCard({required String title, required IconData icon, required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: AppColors.slate500),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.slate900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  Widget _rrScheduleCard() {
    return _ruleCard(
      title: 'R&R Schedule',
      icon: Icons.schedule_outlined,
      children: [
        const Text(
          'Daily Cutoff (IST)',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.slate600),
        ),
        const SizedBox(height: 6),
        _timePicker(
          hour: _rrCutoffHour,
          minute: _rrCutoffMinute,
          period: _rrCutoffPeriod,
          onHourChanged: (v) => setState(() => _rrCutoffHour = v),
          onMinuteChanged: (v) => setState(() => _rrCutoffMinute = v),
          onPeriodChanged: (v) => setState(() => _rrCutoffPeriod = v),
        ),
        const SizedBox(height: 14),
        _checkboxRow(
          'Require HOD review on completion',
          _requireHodReview,
          (v) => setState(() => _requireHodReview = v ?? false),
        ),
      ],
    );
  }

  Widget _attendanceCard() {
    return _ruleCard(
      title: 'Attendance Hours',
      icon: Icons.access_time_outlined,
      children: [
        const Text(
          'Work Start (IST)',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.slate600),
        ),
        const SizedBox(height: 6),
        _timePicker(
          hour: _workStartHour,
          minute: _workStartMinute,
          period: _workStartPeriod,
          onHourChanged: (v) => setState(() => _workStartHour = v),
          onMinuteChanged: (v) => setState(() => _workStartMinute = v),
          onPeriodChanged: (v) => setState(() => _workStartPeriod = v),
        ),
        const SizedBox(height: 14),
        const Text(
          'Work End (IST)',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.slate600),
        ),
        const SizedBox(height: 6),
        _timePicker(
          hour: _workEndHour,
          minute: _workEndMinute,
          period: _workEndPeriod,
          onHourChanged: (v) => setState(() => _workEndHour = v),
          onMinuteChanged: (v) => setState(() => _workEndMinute = v),
          onPeriodChanged: (v) => setState(() => _workEndPeriod = v),
        ),
        const SizedBox(height: 14),
        const Text(
          'Weekly Off',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: AppColors.slate600),
        ),
        const SizedBox(height: 6),
        _weeklyOffSelector(),
      ],
    );
  }

  Widget _timePicker({
    required String hour,
    required String minute,
    required String period,
    required ValueChanged<String> onHourChanged,
    required ValueChanged<String> onMinuteChanged,
    required ValueChanged<String> onPeriodChanged,
  }) {
    return Row(
      children: [
        _timeDropdown(
          value: hour,
          items: List.generate(12, (i) => (i + 1).toString().padLeft(2, '0')),
          onChanged: onHourChanged,
          width: 64,
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Text(':', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.slate500)),
        ),
        _timeDropdown(
          value: minute,
          items: ['00', '15', '30', '45'],
          onChanged: onMinuteChanged,
          width: 64,
        ),
        const SizedBox(width: 6),
        _periodToggle(period, onPeriodChanged),
      ],
    );
  }

  Widget _timeDropdown({
    required String value,
    required List<String> items,
    required ValueChanged<String> onChanged,
    required double width,
  }) {
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: AppColors.slate50,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.slate200),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: items.contains(value) ? value : items.first,
            isExpanded: true,
            isDense: true,
            style: const TextStyle(
              fontSize: 14,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
              color: AppColors.slate900,
            ),
            items: items
                .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                .toList(),
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
        ),
      ),
    );
  }

  Widget _periodToggle(String current, ValueChanged<String> onChanged) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: ['AM', 'PM'].map((p) {
          final active = current == p;
          return GestureDetector(
            onTap: () => onChanged(p),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: active ? AppColors.blue700 : Colors.white,
                borderRadius: BorderRadius.horizontal(
                  left: p == 'AM' ? const Radius.circular(5) : Radius.zero,
                  right: p == 'PM' ? const Radius.circular(5) : Radius.zero,
                ),
              ),
              child: Text(
                p,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: active ? Colors.white : AppColors.slate600,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _weeklyOffSelector() {
    const days = ['Sunday', 'Saturday', 'Friday', 'Monday'];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.slate200),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: days.contains(_weeklyOff) ? _weeklyOff : days.first,
          isExpanded: true,
          isDense: true,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: AppColors.slate900,
          ),
          items: days
              .map((d) => DropdownMenuItem(value: d, child: Text(d)))
              .toList(),
          onChanged: (v) {
            if (v != null) setState(() => _weeklyOff = v);
          },
        ),
      ),
    );
  }

  Widget _checkboxRow(String label, bool value, ValueChanged<bool?> onChanged) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(4),
      child: Row(
        children: [
          SizedBox(
            width: 18,
            height: 18,
            child: Checkbox(
              value: value,
              onChanged: onChanged,
              activeColor: AppColors.blue700,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: AppColors.slate700),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime dt) {
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }
}
