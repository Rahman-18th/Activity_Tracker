import 'package:activity_tracker/core/utils/date_formatter.dart';
import 'package:activity_tracker/data/datasources/local/app_database.dart';
import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:activity_tracker/domain/entities/activity_filter.dart';
import 'package:activity_tracker/domain/entities/ringtone_settings.dart';
import 'package:activity_tracker/domain/repositories/notification_service.dart';
import 'package:activity_tracker/presentation/features/activity/providers/activity_notifier.dart';
import 'package:activity_tracker/presentation/features/notifications/providers/notification_notifier.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _TrackingNotificationService implements NotificationService {
  final List<Activity> scheduledHourly = [];
  final List<String> cancelledHourly = [];
  final List<String> cancelledManual = [];
  final List<String> cancelledTimerEnds = [];
  RingtoneSettings? appliedRingtone;

  @override
  Future<void> initialize({
    void Function(NotificationActionEvent event)? onAction,
  }) async {}

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<void> applyRingtoneSettings(RingtoneSettings settings) async {
    appliedRingtone = settings;
  }

  @override
  Future<void> scheduleActivityReminder({
    required Activity activity,
    required DateTime scheduledAt,
  }) async {}

  @override
  Future<void> cancelReminder(String activityId) async {
    cancelledManual.add(activityId);
  }

  @override
  Future<void> scheduleTimerEndNotification({
    required Activity activity,
    required DateTime endAt,
  }) async {}

  @override
  Future<void> cancelTimerEndNotification(String activityId) async {
    cancelledTimerEnds.add(activityId);
  }

  @override
  Future<void> scheduleHourlyReminders({
    required Activity activity,
    int maxCount = 24,
  }) async {
    scheduledHourly.add(activity);
  }

  @override
  Future<void> cancelHourlyReminders(
    String activityId, {
    int maxCount = 24,
  }) async {
    cancelledHourly.add(activityId);
  }
}

void main() {
  group('RingtoneValidator & RingtoneSettings', () {
    test('menerima file pengingat valid (1–15 dtk, <= 2 MB, format audio didukung)',
        () {
      expect(
        RingtoneValidator.validate(
          fileName: 'chime.mp3',
          fileSizeBytes: 120 * 1024,
          durationMs: 2500,
        ),
        isNull,
      );
      expect(
        RingtoneValidator.validate(
          fileName: 'soft_bell.WAV',
          fileSizeBytes: 500 * 1024,
          durationMs: 15000,
        ),
        isNull,
      );
    });

    test('menolak format tidak didukung, ukuran > 2 MB, dan durasi di luar 1–15 dtk',
        () {
      expect(
        RingtoneValidator.validate(
          fileName: 'video.mp4',
          fileSizeBytes: 100 * 1024,
          durationMs: 3000,
        ),
        isNotNull,
      );
      expect(
        RingtoneValidator.validate(
          fileName: 'lagu.mp3',
          fileSizeBytes: 2 * 1024 * 1024 + 1,
          durationMs: 3000,
        ),
        isNotNull,
      );
      expect(
        RingtoneValidator.validate(
          fileName: 'terlalu_singkat.mp3',
          fileSizeBytes: 40 * 1024,
          durationMs: 600,
        ),
        isNotNull,
      );
      expect(
        RingtoneValidator.validate(
          fileName: 'terlalu_panjang.mp3',
          fileSizeBytes: 300 * 1024,
          durationMs: 16000,
        ),
        isNotNull,
      );
    });

    test('JSON round-trip RingtoneSettings dan suffix channel unik per file', () {
      const a = RingtoneSettings(
        source: RingtoneSource.customFile,
        customFilePath: '/data/ringtones/a.mp3',
        customFileName: 'a.mp3',
        customDurationMs: 2400,
        customFileSizeBytes: 85000,
      );
      const b = RingtoneSettings(
        source: RingtoneSource.customFile,
        customFilePath: '/data/ringtones/b.mp3',
        customFileName: 'b.mp3',
        customDurationMs: 3000,
        customFileSizeBytes: 95000,
      );

      final decoded = RingtoneSettings.fromJson(a.toJson());
      expect(decoded.source, RingtoneSource.customFile);
      expect(decoded.customFileName, 'a.mp3');
      expect(decoded.customDurationMs, 2400);
      expect(a.notificationChannelSuffix, isNot(equals(b.notificationChannelSuffix)));
      expect(
        const RingtoneSettings(source: RingtoneSource.appChime)
            .notificationChannelSuffix,
        'chime',
      );
    });
  });

  group('Jadwal (scheduledAt) & pengingat per jam', () {
    test('serialisasi scheduledAt dan hourlyReminder kompatibel mundur', () {
      final scheduled = DateTime(2026, 12, 21, 9, 0);
      final activity = Activity(
        id: 'sch-1',
        name: 'Sprint Senin',
        durationMinutes: 180,
        scheduledAt: scheduled,
        hourlyReminder: true,
        createdAt: DateTime(2026, 12, 20, 20, 0),
      );
      final json = activity.toJson();
      final decoded = Activity.fromJson(json);
      expect(decoded.scheduledAt, scheduled);
      expect(decoded.hourlyReminder, isTrue);

      json.remove('scheduledAt');
      json.remove('hourlyReminder');
      final legacy = Activity.fromJson(json);
      expect(legacy.scheduledAt, isNull);
      expect(legacy.hourlyReminder, isFalse);
    });

    test('groupActivitiesByDate mengelompokkan berdasarkan scheduledAt dan Besok', () {
      final monday = Activity(
        id: 'mon',
        name: 'Jadwal Senin',
        durationMinutes: 120,
        scheduledAt: DateTime(2026, 12, 21, 9, 0),
        createdAt: DateTime(2026, 12, 25, 10, 0),
      );
      final today = Activity(
        id: 'tod',
        name: 'Tugas Hari Ini',
        durationMinutes: 30,
        createdAt: DateTime(2026, 12, 25, 11, 0),
      );

      final groups = groupActivitiesByDate([monday, today]);
      expect(groups.length, 2);
      expect(groups[0].date, DateTime(2026, 12, 25));
      expect(groups[1].date, DateTime(2026, 12, 21));

      expect(
        formatActivityDateHeader(
          DateTime(2026, 12, 26),
          now: DateTime(2026, 12, 25, 10, 0),
        ),
        'Besok',
      );
      expect(
        formatActivitySchedule(DateTime(2026, 12, 21, 9, 5)),
        'Sen, 21 Des • 09:05',
      );
    });

    test('hourlyReminder dijadwalkan saat dibuat dan dibatalkan saat selesai/hapus',
        () async {
      final db = AppDatabase(NativeDatabase.memory());
      final fakeNotifications = _TrackingNotificationService();
      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          notificationServiceProvider.overrideWithValue(fakeNotifications),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await db.close();
      });

      await container.read(activityNotifierProvider.future);
      final notifier = container.read(activityNotifierProvider.notifier);

      final scheduleTime = DateTime.now().add(const Duration(days: 1));
      await notifier.addActivity(
        'Belajar Panjang',
        180,
        scheduledAt: scheduleTime,
        hourlyReminder: true,
      );
      expect(fakeNotifications.scheduledHourly.length, 1);

      final saved = (await container.read(activityNotifierProvider.future)).first;
      expect(
        hourlyReminderNotificationId(saved.id, 0),
        isNot(equals(hourlyReminderNotificationId(saved.id, 1))),
      );
      expect(
        hourlyReminderNotificationId(saved.id, 0),
        isNot(equals(notificationIdForActivity(saved.id))),
      );

      // Tandai selesai -> pengingat per jam dibatalkan
      await notifier.updateActivity(saved.copyWith(isDone: true));
      expect(fakeNotifications.cancelledHourly, contains(saved.id));

      // Hapus -> seluruh jenis notifikasi dibatalkan
      await notifier.deleteActivity(saved.id);
      expect(fakeNotifications.cancelledManual, contains(saved.id));
      expect(fakeNotifications.cancelledTimerEnds, contains(saved.id));
    });
  });
}
