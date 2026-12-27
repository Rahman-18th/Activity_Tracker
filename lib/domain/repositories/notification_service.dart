import '../entities/activity.dart';
import '../entities/ringtone_settings.dart';

enum NotificationQuickAction {
  complete,
  snooze,
  dismiss;

  static NotificationQuickAction? fromActionId(String? actionId) {
    switch (actionId) {
      case 'complete':
        return NotificationQuickAction.complete;
      case 'snooze':
        return NotificationQuickAction.snooze;
      case 'dismiss':
        return NotificationQuickAction.dismiss;
      default:
        return null;
    }
  }
}

class NotificationActionEvent {
  final String activityId;
  final NotificationQuickAction action;

  const NotificationActionEvent({
    required this.activityId,
    required this.action,
  });
}

/// Hash FNV-1a 32-bit stabil agar notification ID konsisten antar restart app.
int notificationIdForActivity(String activityId) {
  var hash = 0x811c9dc5;
  for (final codeUnit in activityId.codeUnits) {
    hash ^= codeUnit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash & 0x7fffffff;
}

/// Notification ID terpisah untuk alarm otomatis saat timer aktivitas berakhir.
int timerEndNotificationIdForActivity(String activityId) =>
    notificationIdForActivity('timer_end:$activityId');

/// Notification ID terpisah untuk pengingat per jam dalam satu aktivitas terjadwal.
int hourlyReminderNotificationId(String activityId, int hourIndex) =>
    notificationIdForActivity('hourly:$activityId:$hourIndex');

abstract class NotificationService {
  Future<void> initialize({
    void Function(NotificationActionEvent event)? onAction,
  });

  Future<bool> requestPermissions();

  Future<void> applyRingtoneSettings(RingtoneSettings settings);

  Future<void> scheduleActivityReminder({
    required Activity activity,
    required DateTime scheduledAt,
  });

  Future<void> cancelReminder(String activityId);

  Future<void> scheduleTimerEndNotification({
    required Activity activity,
    required DateTime endAt,
  });

  Future<void> cancelTimerEndNotification(String activityId);

  Future<void> scheduleHourlyReminders({
    required Activity activity,
    int maxCount = 24,
  });

  Future<void> cancelHourlyReminders(String activityId, {int maxCount = 24});
}
