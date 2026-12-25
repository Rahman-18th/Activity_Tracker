import 'package:activity_tracker/data/datasources/local/app_database.dart';
import 'package:activity_tracker/domain/entities/activity.dart';
import 'package:activity_tracker/domain/repositories/notification_service.dart';
import 'package:activity_tracker/presentation/features/activity/providers/activity_notifier.dart';
import 'package:activity_tracker/presentation/features/notifications/providers/notification_notifier.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeNotificationService implements NotificationService {
  final List<String> cancelledIds = [];
  final List<({Activity activity, DateTime scheduledAt})> scheduled = [];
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

  test('NotificationQuickAction mem-parse complete dan snooze', () {
    expect(
      NotificationQuickAction.fromActionId('complete'),
      NotificationQuickAction.complete,
    );
    expect(
      NotificationQuickAction.fromActionId('snooze'),
      NotificationQuickAction.snooze,
    );
    expect(NotificationQuickAction.fromActionId('lainnya'), isNull);
    expect(NotificationQuickAction.fromActionId(null), isNull);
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
}
