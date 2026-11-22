import 'package:flutter/material.dart';

import '../../backend/department_service.dart';
import '../../controllers/auth_controller.dart';
import '../../models/department_model.dart';
import '../../theme/app_theme.dart';

class LoginScreen extends StatefulWidget {
  final AuthController authController;

  const LoginScreen({super.key, required this.authController});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _isSignUp = false;
  bool _showPassword = false;
  bool _rememberMe = true;
  bool _forgotOpen = false;

  final _loginEmailCtl = TextEditingController();
  final _loginPasswordCtl = TextEditingController();
  final _loginSecretCtl = TextEditingController();

  final _signupNameCtl = TextEditingController();
  final _signupEmailCtl = TextEditingController();
  final _signupPasswordCtl = TextEditingController();
  final _signupSecretCtl = TextEditingController();
  String? _selectedDeptId;

  final _forgotEmailCtl = TextEditingController();
  String? _forgotMessage;
  String? _successMessage;

  final _loginFormKey = GlobalKey<FormState>();
  final _signupFormKey = GlobalKey<FormState>();

  final _deptService = DepartmentService();
  List<DepartmentModel> _departments = [];
  bool _deptLoadFailed = false;

  @override
  void initState() {
    super.initState();
    _loadDepartments();
  }

  Future<void> _loadDepartments() async {
    try {
      final depts = await _deptService.getActiveDepartments();
      setState(() {
        _departments = depts;
        _deptLoadFailed = false;
      });
    } catch (_) {
      setState(() => _deptLoadFailed = true);
    }
  }

  @override
  void dispose() {
    _loginEmailCtl.dispose();
    _loginPasswordCtl.dispose();
    _loginSecretCtl.dispose();
    _signupNameCtl.dispose();
    _signupEmailCtl.dispose();
    _signupPasswordCtl.dispose();
    _signupSecretCtl.dispose();
    _forgotEmailCtl.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    if (!_loginFormKey.currentState!.validate()) return;
    await widget.authController.signIn(
      email: _loginEmailCtl.text.trim(),
      password: _loginPasswordCtl.text,
      orgSecretCode: _loginSecretCtl.text.trim(),
    );
  }

  Future<void> _handleSignUp() async {
    if (!_signupFormKey.currentState!.validate()) return;
    if (_selectedDeptId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select your department'),
          backgroundColor: AppColors.red600,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    await widget.authController.signUp(
      fullName: _signupNameCtl.text.trim(),
      email: _signupEmailCtl.text.trim(),
      password: _signupPasswordCtl.text,
      roleId: 'hod',
      orgSecretCode: _signupSecretCtl.text.trim(),
      departmentId: _selectedDeptId,
    );
    if (widget.authController.state == AuthState.unauthenticated &&
        widget.authController.errorMessage == null) {
      setState(() {
        _successMessage =
            'Account created! Please wait for the Managing Director to activate your account.';
        _isSignUp = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width >= 1024;

    return Scaffold(
      body: Row(
        children: [
          if (isWide) Expanded(flex: 7, child: _buildBrandingPanel()),
          Expanded(flex: isWide ? 5 : 1, child: _buildFormPanel()),
        ],
      ),
    );
  }

  // ── Left branding panel ──────────────────────────────────

  Widget _buildBrandingPanel() {
    return Container(
      color: AppColors.slate900,
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/vesta_architecture_hero_1795022318144.jpg',
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => CustomPaint(painter: _GridPainter()),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    AppColors.slate950.withAlpha(89),
                    AppColors.slate950.withAlpha(128),
                    AppColors.slate950.withAlpha(230),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(48),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _brandLogo(),
                const Spacer(),
                _brandTagline(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _brandLogo() {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white.withAlpha(26),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Icon(Icons.business, color: Colors.white, size: 24),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'VestaOne',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: -0.5,
              ),
            ),
            Text(
              'Vesta Operations · Coimbatore, Tamil Nadu',
              style: TextStyle(
                  fontSize: 12,
                  color: AppColors.slate300.withAlpha(204)),
            ),
          ],
        ),
      ],
    );
  }

  Widget _brandTagline() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'ENTERPRISE OPERATIONS & WORKFORCE PLATFORM',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            letterSpacing: 1.5,
            color: AppColors.blue300.withAlpha(230),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'One Organization.\nOne Platform.\nComplete Control.',
          style: TextStyle(
            fontSize: 36,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            height: 1.2,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          "Unified governance for Vesta's Managing Director, General Manager, "
          'and department HODs across task execution, recurring '
          'R&R checklists, attendance, and operational reporting.',
          style: TextStyle(
            fontSize: 15,
            color: AppColors.slate200.withAlpha(217),
            height: 1.6,
          ),
        ),
        const SizedBox(height: 28),
        Container(
          padding: const EdgeInsets.only(top: 24),
          decoration: BoxDecoration(
            border:
                Border(top: BorderSide(color: Colors.white.withAlpha(38))),
          ),
          child: Wrap(
            spacing: 20,
            runSpacing: 8,
            children: [
              _featureTag('Role-Based Access Control'),
              Text(' · ',
                  style: TextStyle(color: Colors.white.withAlpha(38))),
              _featureTag('MD-Private Task Isolation'),
              Text(' · ',
                  style: TextStyle(color: Colors.white.withAlpha(38))),
              _featureTag('IST (Asia/Kolkata) Audit Trail'),
            ],
          ),
        ),
      ],
    );
  }

  Widget _featureTag(String t) => Text(t,
      style: TextStyle(
          fontSize: 12, color: AppColors.slate300.withAlpha(179)));

  // ── Right form panel ─────────────────────────────────────

  Widget _buildFormPanel() {
    return Container(
      color: Colors.white,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 48),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListenableBuilder(
              listenable: widget.authController,
              builder: (context, _) => _formContent(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _formContent() {
    final isMobile = MediaQuery.of(context).size.width < 1024;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isMobile) ...[_mobileLogo(), const SizedBox(height: 32)],
        _header(),
        const SizedBox(height: 28),
        if (widget.authController.errorMessage != null) ...[
          _infoBox(
            icon: Icons.error_outline,
            color: AppColors.red600,
            bg: AppColors.red50,
            border: AppColors.red200,
            text: widget.authController.errorMessage!,
            textColor: AppColors.red800,
          ),
          const SizedBox(height: 20),
        ],
        if (_successMessage != null) ...[
          _infoBox(
            icon: Icons.check_circle_outline,
            color: AppColors.emerald700,
            bg: AppColors.emerald50,
            border: AppColors.emerald200,
            text: _successMessage!,
            textColor: AppColors.emerald700,
          ),
          const SizedBox(height: 20),
        ],
        if (_forgotOpen)
          _forgotPasswordForm()
        else if (_isSignUp)
          _signUpForm()
        else
          _loginForm(),
        const SizedBox(height: 24),
        if (!_forgotOpen) _toggleAuthMode(),
      ],
    );
  }

  Widget _mobileLogo() {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.slate900,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.business, color: Colors.white, size: 20),
        ),
        const SizedBox(width: 10),
        const Text(
          'VestaOne',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: AppColors.slate900,
          ),
        ),
      ],
    );
  }

  Widget _header() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _isSignUp ? 'Create your account' : 'Sign in to VestaOne',
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: AppColors.slate900,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _isSignUp
              ? 'Register with your organization secret code to join.'
              : 'Enter your corporate credentials to access your role dashboard.',
          style: const TextStyle(fontSize: 14, color: AppColors.slate600),
        ),
      ],
    );
  }

  Widget _infoBox({
    required IconData icon,
    required Color color,
    required Color bg,
    required Color border,
    required String text,
    Color? textColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 13, color: textColor ?? color),
            ),
          ),
        ],
      ),
    );
  }

  // ── Login form ───────────────────────────────────────────

  Widget _loginForm() {
    final loading = widget.authController.state == AuthState.loading;
    return Form(
      key: _loginFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label('Email'),
          const SizedBox(height: 6),
          TextFormField(
            controller: _loginEmailCtl,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(hintText: 'e.g. md@vesta.in'),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Email is required' : null,
          ),
          const SizedBox(height: 18),
          _label('Password'),
          const SizedBox(height: 6),
          TextFormField(
            controller: _loginPasswordCtl,
            obscureText: !_showPassword,
            decoration: InputDecoration(
              hintText: 'Enter your password',
              suffixIcon: _eyeToggle(),
            ),
            validator: (v) =>
                v == null || v.isEmpty ? 'Password is required' : null,
          ),
          const SizedBox(height: 18),
          _secretCodeField(_loginSecretCtl),
          const SizedBox(height: 18),
          _rememberAndForgot(),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              onPressed: loading ? null : _handleLogin,
              icon: loading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.lock, size: 18),
              label: Text(loading ? 'Signing in...' : 'Login to VestaOne'),
            ),
          ),
        ],
      ),
    );
  }

  // ── Sign-up form ─────────────────────────────────────────

  Widget _signUpForm() {
    final loading = widget.authController.state == AuthState.loading;

    return Form(
      key: _signupFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label('Full Name'),
          const SizedBox(height: 6),
          TextFormField(
            controller: _signupNameCtl,
            textCapitalization: TextCapitalization.words,
            decoration:
                const InputDecoration(hintText: 'e.g. Vikramaditya Sundaram'),
            validator: (v) =>
                v == null || v.trim().isEmpty ? 'Name is required' : null,
          ),
          const SizedBox(height: 18),
          _label('Email'),
          const SizedBox(height: 6),
          TextFormField(
            controller: _signupEmailCtl,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(hintText: 'e.g. name@vesta.in'),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return 'Email is required';
              if (!v.contains('@')) return 'Enter a valid email';
              return null;
            },
          ),
          const SizedBox(height: 18),
          _label('Password'),
          const SizedBox(height: 6),
          TextFormField(
            controller: _signupPasswordCtl,
            obscureText: !_showPassword,
            decoration: InputDecoration(
              hintText: 'Minimum 6 characters',
              suffixIcon: _eyeToggle(),
            ),
            validator: (v) {
              if (v == null || v.isEmpty) return 'Password is required';
              if (v.length < 6) return 'Minimum 6 characters';
              return null;
            },
          ),
          const SizedBox(height: 18),
          _label('Department'),
          const SizedBox(height: 6),
          _departmentSelector(),
          const SizedBox(height: 18),
          _secretCodeField(_signupSecretCtl),
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              onPressed: loading ? null : _handleSignUp,
              icon: loading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.person_add, size: 18),
              label:
                  Text(loading ? 'Creating account...' : 'Create Account'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _departmentSelector() {
    if (_deptLoadFailed) {
      return InkWell(
        onTap: () {
          setState(() => _deptLoadFailed = false);
          _loadDepartments();
        },
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.red200),
            color: AppColors.red50,
          ),
          child: const Row(
            children: [
              Icon(Icons.error_outline, size: 16, color: AppColors.red600),
              SizedBox(width: 10),
              Expanded(child: Text('Failed to load departments. Tap to retry.', style: TextStyle(fontSize: 13, color: AppColors.red600))),
            ],
          ),
        ),
      );
    }

    if (_departments.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppColors.slate200),
          color: Colors.white,
        ),
        child: const Row(
          children: [
            SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 1.5)),
            SizedBox(width: 10),
            Text('Loading departments...', style: TextStyle(fontSize: 13, color: AppColors.slate400)),
          ],
        ),
      );
    }

    return PopupMenuButton<String>(
      onSelected: (id) => setState(() => _selectedDeptId = id),
      offset: const Offset(0, 44),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      elevation: 4,
      itemBuilder: (_) => _departments.map((dept) {
        final selected = dept.id == _selectedDeptId;
        return PopupMenuItem<String>(
          value: dept.id,
          height: 44,
          child: Row(
            children: [
              if (selected)
                const Icon(Icons.check, size: 14, color: AppColors.blue700)
              else
                const SizedBox(width: 14),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      dept.name,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                        color: selected ? AppColors.blue700 : AppColors.slate700,
                      ),
                    ),
                    if (dept.description.isNotEmpty)
                      Text(
                        dept.description,
                        style: const TextStyle(fontSize: 10, color: AppColors.slate400),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(color: AppColors.slate100, borderRadius: BorderRadius.circular(3)),
                child: Text(dept.code, style: const TextStyle(fontSize: 10, fontFamily: 'monospace', color: AppColors.slate500)),
              ),
            ],
          ),
        );
      }).toList(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: _selectedDeptId != null ? AppColors.blue600 : AppColors.slate200, width: _selectedDeptId != null ? 1.5 : 1),
          color: _selectedDeptId != null ? AppColors.blue50 : Colors.white,
        ),
        child: Row(
          children: [
            Icon(Icons.business_outlined, size: 16, color: _selectedDeptId != null ? AppColors.blue700 : AppColors.slate400),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                _selectedDeptId != null
                    ? _departments.firstWhere((d) => d.id == _selectedDeptId).name
                    : 'Select your department',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: _selectedDeptId != null ? FontWeight.w600 : FontWeight.w400,
                  color: _selectedDeptId != null ? AppColors.blue700 : AppColors.slate400,
                ),
              ),
            ),
            Icon(Icons.unfold_more, size: 16, color: _selectedDeptId != null ? AppColors.blue700 : AppColors.slate400),
          ],
        ),
      ),
    );
  }

  // ── Forgot password form ─────────────────────────────────

  Widget _forgotPasswordForm() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.slate50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.slate200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Reset Account Password',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.slate900,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Enter your Vesta work email. HR & Admin will trigger a reset link.',
            style: TextStyle(fontSize: 12, color: AppColors.slate600),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _forgotEmailCtl,
            decoration: const InputDecoration(hintText: 'email@vesta.in'),
          ),
          if (_forgotMessage != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.check_circle,
                    size: 16, color: AppColors.emerald700),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    _forgotMessage!,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.emerald700),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              ElevatedButton(
                onPressed: () => setState(() => _forgotMessage =
                    'Password reset request submitted. Contact HR & Admin.'),
                style: ElevatedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  textStyle: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600),
                ),
                child: const Text('Send Reset Request'),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                onPressed: () => setState(() => _forgotOpen = false),
                style: OutlinedButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  textStyle: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w500),
                ),
                child: const Text('Back to Login'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Shared widgets ───────────────────────────────────────

  Widget _label(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: AppColors.slate700,
      ),
    );
  }

  Widget _eyeToggle() {
    return IconButton(
      icon: Icon(
        _showPassword ? Icons.visibility_off : Icons.visibility,
        size: 20,
        color: AppColors.slate500,
      ),
      onPressed: () => setState(() => _showPassword = !_showPassword),
    );
  }

  Widget _secretCodeField(TextEditingController ctl) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _label('Organization Secret Code'),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.blue50,
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'MD Controlled',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'monospace',
                  color: AppColors.blue700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: ctl,
          textCapitalization: TextCapitalization.characters,
          style: const TextStyle(
            fontFamily: 'monospace',
            letterSpacing: 2,
            fontWeight: FontWeight.w500,
          ),
          decoration: const InputDecoration(
            hintText: 'e.g. VESTA-2026',
            prefixIcon: Padding(
              padding: EdgeInsets.only(left: 12, right: 8),
              child:
                  Icon(Icons.vpn_key, size: 18, color: AppColors.slate400),
            ),
            prefixIconConstraints: BoxConstraints(minWidth: 42),
          ),
          validator: (v) =>
              v == null || v.trim().isEmpty ? 'Secret code is required' : null,
        ),
        const SizedBox(height: 4),
        const Text(
          'Required for all personnel. Active key is managed exclusively by the MD.',
          style: TextStyle(fontSize: 11, color: AppColors.slate500),
        ),
      ],
    );
  }

  Widget _rememberAndForgot() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        InkWell(
          onTap: () => setState(() => _rememberMe = !_rememberMe),
          borderRadius: BorderRadius.circular(4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: Checkbox(
                  value: _rememberMe,
                  onChanged: (v) =>
                      setState(() => _rememberMe = v ?? true),
                  activeColor: AppColors.blue700,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(4)),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'Remember me',
                style:
                    TextStyle(fontSize: 14, color: AppColors.slate700),
              ),
            ],
          ),
        ),
        TextButton(
          onPressed: () => setState(() {
            _forgotOpen = true;
            _forgotMessage = null;
            widget.authController.clearError();
          }),
          style: TextButton.styleFrom(padding: EdgeInsets.zero),
          child: const Text(
            'Forgot password?',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
        ),
      ],
    );
  }

  Widget _toggleAuthMode() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          _isSignUp ? 'Already have an account?' : 'Don\'t have an account?',
          style: const TextStyle(fontSize: 13, color: AppColors.slate500),
        ),
        TextButton(
          onPressed: () => setState(() {
            _isSignUp = !_isSignUp;
            _successMessage = null;
            widget.authController.clearError();
          }),
          child: Text(
            _isSignUp ? 'Sign in' : 'Sign up',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}

class _GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withAlpha(8)
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    const sp = 60.0;
    for (double x = 0; x < size.width; x += sp) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (double y = 0; y < size.height; y += sp) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
