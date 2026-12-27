import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../../../domain/entities/activity.dart';
import '../../../domain/entities/ringtone_settings.dart';
import '../../../domain/repositories/notification_service.dart';
import 'ringtone_platform_service.dart';

class LocalNotificationService implements NotificationService {
  static const int flagInsistent = 4; // android.app.Notification.FLAG_INSISTENT
  static const int alarmTimeoutMs = 30 * 60 * 1000; // 30 menit auto-stop
  static const String channelId = 'activity_reminders_v2_alarm';
  static const String channelName = 'Pengingat Aktivitas';
  static const String channelDescription =
      'Alarm jadwal aktivitas yang berbunyi sampai dimatikan (maks 30 menit).';
  static const String timerEndChannelId = 'activity_timer_end_v2_alarm';
  static const String timerEndChannelName = 'Timer Selesai';
  static const String timerEndChannelDescription =
      'Alarm otomatis saat durasi timer aktivitas berakhir (maks 30 menit).';
  static const String hourlyChannelId = 'activity_hourly_v2_alarm';
  static const String hourlyChannelName = 'Pengingat Per Jam';
  static const String hourlyChannelDescription =
      'Alarm pengingat berkala setiap jam untuk aktivitas terjadwal.';
  static const String iosCategoryId = 'activity_reminder';
  static const String appChimeRawResource = 'activity_chime';

  final FlutterLocalNotificationsPlugin _plugin;
  final RingtonePlatformService _ringtonePlatform;
  RingtoneSettings _ringtoneSettings = const RingtoneSettings();
  String? _customContentUri;
  bool _isInitialized = false;
  void Function(NotificationActionEvent event)? _onAction;

  LocalNotificationService([
    FlutterLocalNotificationsPlugin? plugin,
    RingtonePlatformService? ringtonePlatform,
  ])  : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
        _ringtonePlatform = ringtonePlatform ?? RingtonePlatformService();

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
  Future<void> applyRingtoneSettings(RingtoneSettings settings) async {
    _ringtoneSettings = settings;
    if (settings.source == RingtoneSource.customFile &&
        settings.hasCustomFile) {
      _customContentUri =
          await _ringtonePlatform.getContentUri(settings.customFilePath!);
    } else {
      _customContentUri = null;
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

  AndroidNotificationSound? _resolveAndroidSound() {
    switch (_ringtoneSettings.source) {
      case RingtoneSource.systemDefault:
        return null;
      case RingtoneSource.appChime:
        return const RawResourceAndroidNotificationSound(appChimeRawResource);
      case RingtoneSource.customFile:
        if (_customContentUri != null && _customContentUri!.isNotEmpty) {
          return UriAndroidNotificationSound(_customContentUri!);
        }
        return const RawResourceAndroidNotificationSound(appChimeRawResource);
    }
  }

  NotificationDetails _buildDetails({
    required String baseChannelId,
    required String channelName,
    required String channelDescription,
  }) {
    final suffix = _ringtoneSettings.notificationChannelSuffix;
    final resolvedChannelId = '${baseChannelId}_$suffix';
    final androidSound = _resolveAndroidSound();

    final androidDetails = AndroidNotificationDetails(
      resolvedChannelId,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.max,
      priority: Priority.max,
      category: AndroidNotificationCategory.alarm,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      playSound: true,
      sound: androidSound,
      ongoing: true,
      autoCancel: false,
      fullScreenIntent: true,
      timeoutAfter: alarmTimeoutMs,
      additionalFlags: Int32List.fromList(const [flagInsistent]),
      actions: const [
        AndroidNotificationAction(
          'dismiss',
          'Matikan',
          cancelNotification: true,
          showsUserInterface: false,
        ),
        AndroidNotificationAction(
          'complete',
          'Selesai',
          cancelNotification: true,
          showsUserInterface: true,
        ),
        AndroidNotificationAction(
          'snooze',
          'Tunda 10 mnt',
          cancelNotification: true,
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
        baseChannelId: channelId,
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
        baseChannelId: timerEndChannelId,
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

  @override
  Future<void> scheduleHourlyReminders({
    required Activity activity,
    int maxCount = 24,
  }) async {
    await cancelHourlyReminders(activity.id, maxCount: maxCount);
    final start = activity.scheduledAt;
    if (start == null || !activity.hourlyReminder) {
      return;
    }
    if (!_isInitialized) {
      await initialize(onAction: _onAction);
    }
    if (!_isInitialized) {
      return;
    }

    final now = DateTime.now();
    final end = start.add(Duration(minutes: activity.durationMinutes));
    final details = _buildDetails(
      baseChannelId: hourlyChannelId,
      channelName: hourlyChannelName,
      channelDescription: hourlyChannelDescription,
    );

    var index = 0;
    var cursor = start;
    while (cursor.isBefore(end) && index < maxCount) {
      if (cursor.isAfter(now)) {
        final hh = cursor.hour.toString().padLeft(2, '0');
        final mm = cursor.minute.toString().padLeft(2, '0');
        await _zonedScheduleWithFallback(
          id: hourlyReminderNotificationId(activity.id, index),
          title: index == 0
              ? 'Jadwal dimulai: ${activity.name}'
              : 'Pengingat jam $hh:$mm: ${activity.name}',
          body: 'Tetap fokus (${activity.durationMinutes} menit total).',
          scheduledAt: cursor,
          details: details,
          payload: activity.id,
        );
      }
      index++;
      cursor = start.add(Duration(hours: index));
    }
  }

  @override
  Future<void> cancelHourlyReminders(
    String activityId, {
    int maxCount = 24,
  }) async {
    if (!_isInitialized) {
      return;
    }
    for (var i = 0; i < maxCount; i++) {
      await _plugin.cancel(id: hourlyReminderNotificationId(activityId, i));
    }
  }
}
