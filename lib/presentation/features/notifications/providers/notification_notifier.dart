import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/datasources/local/local_notification_service.dart';
import '../../../../domain/entities/activity.dart';
import '../../../../domain/repositories/notification_service.dart';
import '../../activity/providers/activity_notifier.dart';

const Duration defaultSnoozeDuration = Duration(minutes: 10);

final notificationServiceProvider = Provider<NotificationService>((ref) {
  return LocalNotificationService();
});

final notificationControllerProvider = Provider<NotificationController>((ref) {
  return NotificationController(ref);
});

class NotificationController {
  final Ref _ref;

  NotificationController(this._ref);

  Future<void> initialize() async {
    final service = _ref.read(notificationServiceProvider);
    await service.initialize(onAction: handleAction);
  }

  Future<void> handleAction(NotificationActionEvent event) async {
    final activities = _ref.read(activityNotifierProvider).value ?? const [];
    Activity? target;
    for (final activity in activities) {
      if (activity.id == event.activityId) {
        target = activity;
        break;
      }
    }
    if (target == null) {
      return;
    }

    switch (event.action) {
      case NotificationQuickAction.complete:
        await _ref
            .read(activityNotifierProvider.notifier)
            .finishActivity(target);
        await _ref.read(notificationServiceProvider).cancelReminder(target.id);
      case NotificationQuickAction.snooze:
        final now = DateTime.now();
        final nextTime = now.add(defaultSnoozeDuration);
        await _ref.read(activityNotifierProvider.notifier).deferActivity(
              target,
              by: defaultSnoozeDuration,
              now: now,
            );
        await _ref.read(notificationServiceProvider).scheduleActivityReminder(
              activity: target,
              scheduledAt: nextTime,
            );
      case NotificationQuickAction.dismiss:
        final service = _ref.read(notificationServiceProvider);
        await service.cancelTimerEndNotification(target.id);
        await service.cancelReminder(target.id);
        await service.cancelHourlyReminders(target.id);
    }
  }

  Future<bool> scheduleReminder({
    required Activity activity,
    required DateTime scheduledAt,
  }) async {
    final service = _ref.read(notificationServiceProvider);
    final granted = await service.requestPermissions();
    if (!granted) {
      return false;
    }
    await service.scheduleActivityReminder(
      activity: activity,
      scheduledAt: scheduledAt,
    );
    return true;
  }

  Future<void> cancelReminder(String activityId) {
    return _ref.read(notificationServiceProvider).cancelReminder(activityId);
  }
}
