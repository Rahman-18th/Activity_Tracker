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
  static const String timerEndChannelId = 'activity_timer_end';
  static const String timerEndChannelName = 'Timer Selesai';
  static const String timerEndChannelDescription =
      'Notifikasi otomatis saat durasi timer aktivitas berakhir.';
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
        final granted =
            (await androidPlugin?.requestNotificationsPermission()) ?? false;
        if (granted && androidPlugin != null) {
          final canExact =
              (await androidPlugin.canScheduleExactNotifications()) ?? true;
          if (!canExact) {
            await androidPlugin.requestExactAlarmsPermission();
          }
        }
        return granted;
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

  Future<AndroidScheduleMode> _resolveScheduleMode() async {
    if (defaultTargetPlatform != TargetPlatform.android) {
      return AndroidScheduleMode.exactAllowWhileIdle;
    }
    try {
      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final canExact =
          (await androidPlugin?.canScheduleExactNotifications()) ?? false;
      return canExact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
    } catch (_) {
      return AndroidScheduleMode.inexactAllowWhileIdle;
    }
  }

  NotificationDetails _buildDetails({
    required String channelId,
    required String channelName,
    required String channelDescription,
  }) {
    final androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      actions: const [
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

    return NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );
  }

  Future<void> _zonedScheduleWithFallback({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledAt,
    required NotificationDetails details,
    required String payload,
  }) async {
    final scheduleMode = await _resolveScheduleMode();
    final tzDate = tz.TZDateTime.from(scheduledAt, tz.local);
    try {
      await _plugin.zonedSchedule(
        id: id,
        title: title,
        body: body,
        scheduledDate: tzDate,
        notificationDetails: details,
        androidScheduleMode: scheduleMode,
        payload: payload,
      );
    } catch (_) {
      if (scheduleMode == AndroidScheduleMode.exactAllowWhileIdle) {
        await _plugin.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: tzDate,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: payload,
        );
      }
    }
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

    await _zonedScheduleWithFallback(
      id: notificationIdForActivity(activity.id),
      title: 'Waktunya: ${activity.name}',
      body: 'Target durasi ${activity.durationMinutes} menit.',
      scheduledAt: safeTime,
      details: _buildDetails(
        channelId: channelId,
        channelName: channelName,
        channelDescription: channelDescription,
      ),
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

  @override
  Future<void> scheduleTimerEndNotification({
    required Activity activity,
    required DateTime endAt,
  }) async {
    if (!endAt.isAfter(DateTime.now())) {
      await cancelTimerEndNotification(activity.id);
      return;
    }
    if (!_isInitialized) {
      await initialize(onAction: _onAction);
    }
    if (!_isInitialized) {
      return;
    }

    await _zonedScheduleWithFallback(
      id: timerEndNotificationIdForActivity(activity.id),
      title: 'Waktu selesai: ${activity.name}',
      body: 'Target durasi ${activity.durationMinutes} menit sudah tercapai.',
      scheduledAt: endAt,
      details: _buildDetails(
        channelId: timerEndChannelId,
        channelName: timerEndChannelName,
        channelDescription: timerEndChannelDescription,
      ),
      payload: activity.id,
    );
  }

  @override
  Future<void> cancelTimerEndNotification(String activityId) async {
    if (!_isInitialized) {
      return;
    }
    await _plugin.cancel(id: timerEndNotificationIdForActivity(activityId));
  }
}
