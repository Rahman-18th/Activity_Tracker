import 'package:activity_tracker/data/datasources/local/app_database.dart';
import 'package:activity_tracker/data/datasources/local/local_notification_service.dart';
import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:activity_tracker/domain/entities/ringtone_settings.dart';
import 'package:activity_tracker/domain/repositories/notification_service.dart';
import 'package:activity_tracker/presentation/features/activity/providers/activity_notifier.dart';
import 'package:activity_tracker/presentation/features/notifications/providers/notification_notifier.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeNotificationService implements NotificationService {
  final List<String> cancelledIds = [];
  final List<String> cancelledTimerEndIds = [];
  final List<({Activity activity, DateTime scheduledAt})> scheduled = [];
  final List<({Activity activity, DateTime endAt})> scheduledTimerEnds = [];
  void Function(NotificationActionEvent event)? callback;

  @override
  Future<void> initialize({
    void Function(NotificationActionEvent event)? onAction,
  }) async {
    callback = onAction;
  }

  @override
  Future<bool> requestPermissions() async => true;

  @override
  Future<void> scheduleActivityReminder({
    required Activity activity,
    required DateTime scheduledAt,
  }) async {
    scheduled.add((activity: activity, scheduledAt: scheduledAt));
  }

  @override
  Future<void> cancelReminder(String activityId) async {
    cancelledIds.add(activityId);
  }

  @override
  Future<void> scheduleTimerEndNotification({
    required Activity activity,
    required DateTime endAt,
  }) async {
    scheduledTimerEnds.add((activity: activity, endAt: endAt));
  }

  @override
  Future<void> cancelTimerEndNotification(String activityId) async {
    cancelledTimerEndIds.add(activityId);
  }

  @override
  Future<void> applyRingtoneSettings(RingtoneSettings settings) async {}

  @override
  Future<void> scheduleHourlyReminders({
    required Activity activity,
    int maxCount = 24,
  }) async {}

  @override
  Future<void> cancelHourlyReminders(
    String activityId, {
    int maxCount = 24,
  }) async {}
}

void main() {
  test('notificationIdForActivity deterministik dan non-negatif', () {
    final id1 = notificationIdForActivity('act-123');
    final id2 = notificationIdForActivity('act-123');
    final id3 = notificationIdForActivity('act-456');

    expect(id1, equals(id2));
    expect(id1, greaterThanOrEqualTo(0));
    expect(id1, isNot(equals(id3)));
  });

  test('NotificationQuickAction mem-parse complete, snooze, dan dismiss', () {
    expect(
      NotificationQuickAction.fromActionId('complete'),
      NotificationQuickAction.complete,
    );
    expect(
      NotificationQuickAction.fromActionId('snooze'),
      NotificationQuickAction.snooze,
    );
    expect(
      NotificationQuickAction.fromActionId('dismiss'),
      NotificationQuickAction.dismiss,
    );
    expect(NotificationQuickAction.fromActionId('lainnya'), isNull);
    expect(NotificationQuickAction.fromActionId(null), isNull);
    expect(LocalNotificationService.flagInsistent, 4);
    expect(LocalNotificationService.alarmTimeoutMs, 30 * 60 * 1000);
  });

  test('aksi cepat Matikan membatalkan alarm tanpa menandai aktivitas selesai',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    final fakeNotifications = _FakeNotificationService();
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
    await container
        .read(activityNotifierProvider.notifier)
        .addActivity('Alarm Berjalan', 5);
    final activity = (await container.read(activityNotifierProvider.future)).first;

    final controller = container.read(notificationControllerProvider);
    await controller.initialize();
    await controller.handleAction(
      NotificationActionEvent(
        activityId: activity.id,
        action: NotificationQuickAction.dismiss,
      ),
    );

    final afterDismiss =
        (await container.read(activityNotifierProvider.future)).first;
    expect(afterDismiss.isDone, isFalse);
    expect(fakeNotifications.cancelledTimerEndIds, [activity.id]);
    expect(fakeNotifications.cancelledIds, [activity.id]);
  });

  test('aksi cepat Selesai menandai aktivitas done dan Tunda menjadwalkan +10 menit',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    final fakeNotifications = _FakeNotificationService();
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
    await container
        .read(activityNotifierProvider.notifier)
        .addActivity('Belajar Notifikasi', 25);
    final activity = (await container.read(activityNotifierProvider.future)).first;

    final controller = container.read(notificationControllerProvider);
    await controller.initialize();

    // Uji aksi Tunda
    final beforeSnooze = DateTime.now();
    await controller.handleAction(
      NotificationActionEvent(
        activityId: activity.id,
        action: NotificationQuickAction.snooze,
      ),
    );
    expect(fakeNotifications.scheduled.length, 1);
    final snoozedAt = fakeNotifications.scheduled.first.scheduledAt;
    expect(snoozedAt.difference(beforeSnooze).inMinutes, greaterThanOrEqualTo(9));
    final afterSnooze =
        (await container.read(activityNotifierProvider.future)).first;
    expect(afterSnooze.deferCount, 1);

    // Uji aksi Selesai
    await controller.handleAction(
      NotificationActionEvent(
        activityId: activity.id,
        action: NotificationQuickAction.complete,
      ),
    );
    final afterComplete =
        (await container.read(activityNotifierProvider.future)).first;
    expect(afterComplete.isDone, isTrue);
    expect(fakeNotifications.cancelledIds, [activity.id]);
  });

  test('alarm otomatis selesai timer dijadwalkan saat mulai, dibatalkan saat jeda, dan dihitung ulang saat lanjut',
      () async {
    final db = AppDatabase(NativeDatabase.memory());
    final fakeNotifications = _FakeNotificationService();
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
    await notifier.addActivity('Timer Otomatis', 30);
    var activity = (await container.read(activityNotifierProvider.future)).first;

    // ID timer end berbeda dengan ID pengingat manual
    expect(
      timerEndNotificationIdForActivity(activity.id),
      isNot(equals(notificationIdForActivity(activity.id))),
    );

    // Mulai -> dijadwalkan 30 menit ke depan
    final t0 = DateTime(2026, 12, 25, 10, 0, 0);
    await notifier.startActivity(activity, now: t0);
    expect(fakeNotifications.scheduledTimerEnds.length, 1);
    expect(
      fakeNotifications.scheduledTimerEnds.last.endAt,
      DateTime(2026, 12, 25, 10, 30, 0),
    );

    // Jeda setelah 10 menit -> alarm dibatalkan
    activity = (await container.read(activityNotifierProvider.future)).first;
    final tPause = DateTime(2026, 12, 25, 10, 10, 0);
    await notifier.pauseActivity(activity, now: tPause);
    expect(fakeNotifications.cancelledTimerEndIds, [activity.id]);

    // Lanjut setelah jeda 15 menit -> sisa 20 menit -> jam berakhir 10:45
    activity = (await container.read(activityNotifierProvider.future)).first;
    final tResume = DateTime(2026, 12, 25, 10, 25, 0);
    await notifier.resumeActivity(activity, now: tResume);
    expect(fakeNotifications.scheduledTimerEnds.length, 2);
    expect(
      fakeNotifications.scheduledTimerEnds.last.endAt,
      DateTime(2026, 12, 25, 10, 45, 0),
    );

    // Hapus -> membatalkan alarm timer end dan pengingat manual
    await notifier.deleteActivity(activity.id);
    expect(fakeNotifications.cancelledTimerEndIds.last, activity.id);
    expect(fakeNotifications.cancelledIds, [activity.id]);
  });
}
