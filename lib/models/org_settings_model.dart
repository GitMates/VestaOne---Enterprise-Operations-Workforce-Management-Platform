class OrgSettingsModel {
  final String orgName;
  final String orgSecretCode;
  final String timezone;
  final String dateFormat;
  final String rrDailyCutoff;
  final bool rrRequireHodReview;
  final String workStartTime;
  final String workEndTime;
  final String weeklyOff;
  final String? updatedBy;
  final DateTime updatedAt;

  OrgSettingsModel({
    required this.orgName,
    required this.orgSecretCode,
    required this.timezone,
    required this.dateFormat,
    required this.rrDailyCutoff,
    required this.rrRequireHodReview,
    required this.workStartTime,
    required this.workEndTime,
    required this.weeklyOff,
    this.updatedBy,
    required this.updatedAt,
  });

  factory OrgSettingsModel.fromJson(Map<String, dynamic> json) {
    return OrgSettingsModel(
      orgName: json['org_name'] as String,
      orgSecretCode: json['org_secret_code'] as String,
      timezone: json['timezone'] as String,
      dateFormat: json['date_format'] as String,
      rrDailyCutoff: json['rr_daily_cutoff'] as String? ?? '06:00 PM',
      rrRequireHodReview: json['rr_require_hod_review'] as bool? ?? false,
      workStartTime: json['work_start_time'] as String? ?? '09:00 AM',
      workEndTime: json['work_end_time'] as String? ?? '06:00 PM',
      weeklyOff: json['weekly_off'] as String? ?? 'Sunday',
      updatedBy: json['updated_by'] as String?,
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}
