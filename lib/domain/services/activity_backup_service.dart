import 'dart:convert';

import '../entities/activity.dart';

class BackupPayload {
  final List<Activity> activities;
  final String? themeMode;

  const BackupPayload({
    required this.activities,
    this.themeMode,
  });
}

class ActivityBackupService {
  static const int backupSchemaVersion = 1;
  static const List<String> allowedThemeModes = ['system', 'light', 'dark'];

  static String exportToJson({
    required List<Activity> activities,
    required String themeMode,
    DateTime? exportedAt,
  }) {
    final payload = {
      'version': backupSchemaVersion,
      'exportedAt': (exportedAt ?? DateTime.now()).toIso8601String(),
      'settings': {
        'themeMode': allowedThemeModes.contains(themeMode) ? themeMode : 'system',
      },
      'activities': activities.map((activity) => activity.toJson()).toList(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static BackupPayload importFromJson(String rawJson) {
    if (rawJson.trim().isEmpty) {
      throw const FormatException('JSON cadangan tidak boleh kosong.');
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(rawJson);
    } on FormatException {
      throw const FormatException('Format JSON tidak valid.');
    }

    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Struktur root JSON harus berupa objek.');
    }

    final activitiesRaw = decoded['activities'];
    if (activitiesRaw is! List) {
      throw const FormatException('Field "activities" harus berupa daftar.');
    }

    final activities = <Activity>[];
    for (var i = 0; i < activitiesRaw.length; i++) {
      final item = activitiesRaw[i];
      if (item is! Map<String, dynamic>) {
        throw FormatException('Item aktivitas ke-${i + 1} harus berupa objek.');
      }
      activities.add(Activity.fromJson(item));
    }

    String? themeMode;
    final settingsRaw = decoded['settings'];
    if (settingsRaw != null) {
      if (settingsRaw is! Map<String, dynamic>) {
        throw const FormatException('Field "settings" harus berupa objek.');
      }
      final modeRaw = settingsRaw['themeMode'];
      if (modeRaw != null) {
        if (modeRaw is! String || !allowedThemeModes.contains(modeRaw)) {
          throw const FormatException(
            'Nilai "settings.themeMode" harus system, light, atau dark.',
          );
        }
        themeMode = modeRaw;
      }
    }

    return BackupPayload(activities: activities, themeMode: themeMode);
  }
}
