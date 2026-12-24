import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:activity_tracker/domain/services/activity_backup_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ActivityBackupService', () {
    test('export dan import JSON menjaga seluruh field aktivitas dan tema', () {
      final activities = [
        Activity(
          id: 'b-1',
          name: 'Olahraga',
          durationMinutes: 45,
          status: ActivityStatus.done,
          actualDurationMinutes: 42,
          elapsedSeconds: 2520,
          createdAt: DateTime(2026, 12, 25, 6, 0),
        ),
        Activity(
          id: 'b-2',
          name: 'Belajar Dart',
          durationMinutes: 30,
          status: ActivityStatus.paused,
          startedAt: null,
          elapsedSeconds: 600,
          createdAt: DateTime(2026, 12, 25, 9, 0),
        ),
      ];

      final exported = ActivityBackupService.exportToJson(
        activities: activities,
        themeMode: 'dark',
        exportedAt: DateTime(2026, 12, 25, 10, 0),
      );

      final imported = ActivityBackupService.importFromJson(exported);
      expect(imported.themeMode, 'dark');
      expect(imported.activities, activities);
    });

    test('import mendukung JSON lama yang hanya memakai field isDone', () {
      const legacyJson = '''
      {
        "activities": [
          {
            "id": "old-1",
            "name": "Tugas Lama",
            "durationMinutes": 20,
            "isDone": true,
            "createdAt": "2026-12-24T08:00:00.000"
          }
        ]
      }
      ''';

      final imported = ActivityBackupService.importFromJson(legacyJson);
      expect(imported.themeMode, isNull);
      expect(imported.activities.length, 1);
      expect(imported.activities.first.status, ActivityStatus.done);
      expect(imported.activities.first.isDone, isTrue);
    });

    test('import menolak JSON kosong, rusak, atau field tidak valid', () {
      expect(
        () => ActivityBackupService.importFromJson('   '),
        throwsFormatException,
      );
      expect(
        () => ActivityBackupService.importFromJson('{not json'),
        throwsFormatException,
      );
      expect(
        () => ActivityBackupService.importFromJson('[]'),
        throwsFormatException,
      );
      expect(
        () => ActivityBackupService.importFromJson('{"activities": "bukan"}'),
        throwsFormatException,
      );
      expect(
        () => ActivityBackupService.importFromJson(
          '{"activities": [], "settings": {"themeMode": "purple"}}',
        ),
        throwsFormatException,
      );
      expect(
        () => ActivityBackupService.importFromJson(
          '{"activities": [{"id": "x", "name": "", "durationMinutes": 10, "createdAt": "2026-12-25T08:00:00.000"}]}',
        ),
        throwsFormatException,
      );
    });
  });
}
