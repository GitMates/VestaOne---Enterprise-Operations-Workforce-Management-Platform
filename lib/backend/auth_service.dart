import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/employee_model.dart';
import 'supabase_client.dart';

class AuthService {
  Future<bool> verifyOrgSecretCode(String code) async {
    final result = await supabase.rpc(
      'verify_org_secret_code',
      params: {'code': code},
    );
    return result as bool;
  }

  Future<EmployeeModel> signIn({
    required String email,
    required String password,
    required String orgSecretCode,
  }) async {
    final codeValid = await verifyOrgSecretCode(orgSecretCode);
    if (!codeValid) {
      throw const AuthException('Invalid organization secret code');
    }

    final authResponse = await supabase.auth.signInWithPassword(
      email: email,
      password: password,
    );

    if (authResponse.user == null) {
      throw const AuthException('Invalid email or password');
    }

    final profileData = await supabase
        .from('profiles')
        .select()
        .eq('id', authResponse.user!.id)
        .maybeSingle();

    if (profileData == null) {
      await supabase.auth.signOut();
      throw const AuthException(
        'Profile not found. Please contact the administrator.',
      );
    }

    final profile = EmployeeModel.fromJson(profileData);

    if (!profile.isActive) {
      await supabase.auth.signOut();
      if (profile.isPending) {
        throw const AuthException(
          'Your account is pending approval by the Managing Director.',
        );
      }
      throw const AuthException('Your account has been deactivated.');
    }

    return profile;
  }

  Future<void> signUp({
    required String fullName,
    required String email,
    required String password,
    required String roleId,
    required String orgSecretCode,
    String? departmentId,
  }) async {
    final codeValid = await verifyOrgSecretCode(orgSecretCode);
    if (!codeValid) {
      throw const AuthException('Invalid organization secret code');
    }

    final authResponse = await supabase.auth.signUp(
      email: email,
      password: password,
    );

    if (authResponse.user == null) {
      throw const AuthException('Failed to create account. Please try again.');
    }

    try {
      final employeeCode =
          await supabase.rpc('generate_employee_code') as String;

      final profileData = <String, dynamic>{
        'id': authResponse.user!.id,
        'employee_code': employeeCode,
        'full_name': fullName,
        'email': email,
        'role_id': roleId,
        'status': 'pending',
      };
      if (departmentId != null) profileData['department_id'] = departmentId;

      await supabase.from('profiles').insert(profileData);
    } catch (e) {
      await supabase.auth.signOut();
      rethrow;
    }
  }

  Future<EmployeeModel?> getCurrentProfile() async {
    final user = supabase.auth.currentUser;
    if (user == null) return null;

    final data = await supabase
        .from('profiles')
        .select()
        .eq('id', user.id)
        .maybeSingle();

    if (data == null) return null;
    return EmployeeModel.fromJson(data);
  }

  Future<void> signOut() async {
    await supabase.auth.signOut();
  }

  bool get isAuthenticated => supabase.auth.currentUser != null;
}
