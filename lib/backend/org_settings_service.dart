import '../models/org_settings_model.dart';
import 'supabase_client.dart';

class OrgSettingsService {
  Future<OrgSettingsModel?> getSettings() async {
    final data = await supabase
        .from('org_settings')
        .select()
        .eq('id', 1)
        .maybeSingle();

    if (data == null) return null;
    return OrgSettingsModel.fromJson(data);
  }

  Future<void> updateSecretCode(String newCode) async {
    await supabase.from('org_settings').update({
      'org_secret_code': newCode,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
      'updated_by': supabase.auth.currentUser?.id,
    }).eq('id', 1);
  }

  Future<void> updateSettings(Map<String, dynamic> updates) async {
    await supabase.from('org_settings').update(updates).eq('id', 1);
  }
}
