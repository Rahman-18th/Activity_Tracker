import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../../../domain/entities/activity.dart';
import '../../../domain/repositories/notification_service.dart';

class LocalNotificationService implements NotificationService {
  static const String channelId = 'activity_reminders';
  static const String channelName = 'Pengingat Aktivitas';
  static const String channelDescription =
      'Notifikasi jadwal aktivitas dengan aksi cepat Selesai dan Tunda.';
  static const String iosCategoryId = 'activity_reminder';

  final FlutterLocalNotificationsPlugin _plugin;
  bool _isInitialized = false;
  void Function(NotificationActionEvent event)? _onAction;

  LocalNotificationService([FlutterLocalNotificationsPlugin? plugin])
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  void _handleResponse(NotificationResponse response) {
    final activityId = response.payload;
    final action = NotificationQuickAction.fromActionId(response.actionId);
    if (activityId == null || activityId.isEmpty || action == null) {
      return;
    }
    _onAction?.call(
      NotificationActionEvent(activityId: activityId, action: action),
    );
  }

  @override
  Future<void> initialize({
    void Function(NotificationActionEvent event)? onAction,
  }) async {
    _onAction = onAction;
    if (_isInitialized || kIsWeb) {
      return;
    }

    try {
      tz_data.initializeTimeZones();

      const androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      final darwinSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
        notificationCategories: [
          DarwinNotificationCategory(
            iosCategoryId,
            actions: [
              DarwinNotificationAction.plain(
                'complete',
                'Selesai',
                options: const {DarwinNotificationActionOption.foreground},
              ),
              DarwinNotificationAction.plain(
                'snooze',
                'Tunda 10 mnt',
                options: const {DarwinNotificationActionOption.foreground},
              ),
            ],
          ),
        ],
      );

      final settings = InitializationSettings(
        android: androidSettings,
        iOS: darwinSettings,
        macOS: darwinSettings,
      );

      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: _handleResponse,
      );
      _isInitialized = true;
    } catch (_) {
      // Aman diabaikan di lingkungan test atau platform tanpa channel plugin.
    }
  }

  @override
  Future<bool> requestPermissions() async {
    if (kIsWeb) {
      return false;
    }
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        return (await androidPlugin?.requestNotificationsPermission()) ?? false;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final iosPlugin = _plugin.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
        return (await iosPlugin?.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            )) ??
            false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  NotificationDetails _buildDetails() {
    const androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      actions: [
        AndroidNotificationAction(
          'complete',
          'Selesai',
          showsUserInterface: true,
        ),
        AndroidNotificationAction(
          'snooze',
          'Tunda 10 mnt',
          showsUserInterface: true,
        ),
      ],
    );

    const darwinDetails = DarwinNotificationDetails(
      categoryIdentifier: iosCategoryId,
    );

    return const NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );
  }

  @override
  Future<void> scheduleActivityReminder({
    required Activity activity,
    required DateTime scheduledAt,
  }) async {
    if (!_isInitialized) {
      await initialize(onAction: _onAction);
    }
    if (!_isInitialized) {
      return;
    }

    final safeTime = scheduledAt.isAfter(DateTime.now())
        ? scheduledAt
        : DateTime.now().add(const Duration(seconds: 5));

    await _plugin.zonedSchedule(
      id: notificationIdForActivity(activity.id),
      title: 'Waktunya: ${activity.name}',
      body: 'Target durasi ${activity.durationMinutes} menit.',
      scheduledDate: tz.TZDateTime.from(safeTime, tz.local),
      notificationDetails: _buildDetails(),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: activity.id,
    );
  }

  @override
  Future<void> cancelReminder(String activityId) async {
    if (!_isInitialized) {
      return;
    }
    await _plugin.cancel(id: notificationIdForActivity(activityId));
  }
}
