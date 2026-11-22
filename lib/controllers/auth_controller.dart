import 'package:flutter/foundation.dart';

import '../backend/auth_service.dart';
import '../backend/org_settings_service.dart';
import '../backend/supabase_client.dart';
import '../models/employee_model.dart';

enum AuthState { initial, loading, authenticated, unauthenticated, error }

class AuthController extends ChangeNotifier {
  final AuthService _authService = AuthService();
  final OrgSettingsService _orgSettingsService = OrgSettingsService();

  AuthState _state = AuthState.initial;
  EmployeeModel? _currentUser;
  String? _errorMessage;
  DateTime? _sessionStartedAt;

  AuthState get state => _state;
  EmployeeModel? get currentUser => _currentUser;
  String? get errorMessage => _errorMessage;
  bool get isAuthenticated => _state == AuthState.authenticated;

  Future<void> initialize() async {
    _state = AuthState.loading;
    notifyListeners();

    try {
      final profile = await _authService.getCurrentProfile();
      if (profile != null && profile.isActive) {
        if (!profile.isMD) {
          final codeChanged = await _hasSecretCodeChangedSinceLogin();
          if (codeChanged) {
            await _authService.signOut();
            _state = AuthState.unauthenticated;
            _errorMessage =
                'Organization secret code has been changed. Please re-login with the new code.';
            notifyListeners();
            return;
          }
        }
        _currentUser = profile;
        _state = AuthState.authenticated;
      } else {
        _state = AuthState.unauthenticated;
        if (profile != null && !profile.isActive) {
          await _authService.signOut();
        }
      }
    } catch (e) {
      _state = AuthState.unauthenticated;
    }

    notifyListeners();
  }

  Future<bool> _hasSecretCodeChangedSinceLogin() async {
    try {
      final session = supabase.auth.currentSession;
      if (session == null) return false;

      final loginTime = _sessionStartedAt ??
          DateTime.fromMillisecondsSinceEpoch(
            (session.expiresAt ?? 0) * 1000 -
                const Duration(hours: 1).inMilliseconds,
          );

      final settings = await _orgSettingsService.getSettings();
      if (settings == null) return false;

      return settings.updatedAt.isAfter(loginTime);
    } catch (_) {
      return false;
    }
  }

  Future<void> signIn({
    required String email,
    required String password,
    required String orgSecretCode,
  }) async {
    _state = AuthState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentUser = await _authService.signIn(
        email: email,
        password: password,
        orgSecretCode: orgSecretCode,
      );
      _sessionStartedAt = DateTime.now().toUtc();
      _state = AuthState.authenticated;
    } catch (e) {
      _state = AuthState.error;
      _errorMessage = _parseError(e);
    }

    notifyListeners();
  }

  Future<void> signUp({
    required String fullName,
    required String email,
    required String password,
    required String roleId,
    required String orgSecretCode,
    String? departmentId,
  }) async {
    _state = AuthState.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authService.signUp(
        fullName: fullName,
        email: email,
        password: password,
        roleId: roleId,
        orgSecretCode: orgSecretCode,
        departmentId: departmentId,
      );
      await _authService.signOut();
      _state = AuthState.unauthenticated;
    } catch (e) {
      _state = AuthState.error;
      _errorMessage = _parseError(e);
    }

    notifyListeners();
  }

  Future<void> signOut() async {
    await _authService.signOut();
    _currentUser = null;
    _state = AuthState.unauthenticated;
    _errorMessage = null;
    notifyListeners();
  }

  void clearError() {
    _errorMessage = null;
    if (_state == AuthState.error) {
      _state = AuthState.unauthenticated;
    }
    notifyListeners();
  }

  String _parseError(Object e) {
    final msg = e.toString();
    if (msg.contains('Invalid login credentials')) {
      return 'Invalid email or password.';
    }
    if (msg.contains('Email not confirmed')) {
      return 'Please verify your email address.';
    }
    if (msg.contains('User already registered')) {
      return 'An account with this email already exists.';
    }
    if (msg.contains('AuthException:')) {
      return msg.replaceFirst(RegExp(r'.*AuthException:\s*'), '');
    }
    if (msg.contains('Exception:')) {
      return msg.replaceFirst(RegExp(r'.*Exception:\s*'), '');
    }
    return 'Something went wrong. Please try again.';
  }
}
