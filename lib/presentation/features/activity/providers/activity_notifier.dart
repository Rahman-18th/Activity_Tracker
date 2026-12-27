import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/datasources/local/app_database.dart';
import '../../../../data/repositories/drift_activity_repository.dart';
import '../../../../domain/entities/activity.dart';
import '../../../../domain/entities/activity_filter.dart';
import '../../../../domain/repositories/activity_repository.dart';
import '../../../../domain/services/activity_timer.dart';
import '../../../../domain/services/micro_mission_service.dart';
import '../../notifications/providers/notification_notifier.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final driftActivityRepositoryProvider =
    Provider<DriftActivityRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return DriftActivityRepository(db);
});

final activityRepositoryProvider = Provider<ActivityRepository>((ref) {
  return ref.watch(driftActivityRepositoryProvider);
});

final activityFilterProvider =
    NotifierProvider<ActivityFilterNotifier, ActivityFilter>(
  ActivityFilterNotifier.new,
);

class ActivityFilterNotifier extends Notifier<ActivityFilter> {
  @override
  ActivityFilter build() => ActivityFilter.all;

  void setFilter(ActivityFilter filter) {
    state = filter;
  }
}

final activityNotifierProvider =
    AsyncNotifierProvider<ActivityNotifier, List<Activity>>(
  ActivityNotifier.new,
);

class ActivityNotifier extends AsyncNotifier<List<Activity>> {
  @override
  Future<List<Activity>> build() async {
    final repository = ref.watch(activityRepositoryProvider);
    return repository.getActivities();
  }

  Future<bool> _mutate(Future<void> Function(ActivityRepository repo) op) async {
    final repository = ref.read(activityRepositoryProvider);
    try {
      await op(repository);
      final updated = await repository.getActivities();
      if (!ref.mounted) {
        return false;
      }
      state = AsyncData(updated);
      return true;
    } catch (err, stack) {
      if (!ref.mounted) {
        return false;
      }
      if (!state.hasValue) {
        state = AsyncError(err, stack);
      }
      return false;
    }
  }

  Future<bool> addActivity(
    String name,
    int durationMinutes, {
    EnergyLevel energyLevel = EnergyLevel.medium,
    DateTime? scheduledAt,
    bool hourlyReminder = false,
  }) async {
    final nowUtc = truncateToUtcSeconds(DateTime.now());
    final newActivity = Activity(
      name: name,
      durationMinutes: durationMinutes,
      scheduledAt: scheduledAt,
      hourlyReminder: scheduledAt != null && hourlyReminder,
      energyLevel: energyLevel,
      syncStatus: SyncStatus.pendingCreate,
      version: 1,
      updatedAt: nowUtc,
    );
    final ok = await _mutate((repo) => repo.addActivity(newActivity));
    if (ok && ref.mounted) {
      await _syncHourlyReminders(newActivity);
    }
    return ok;
  }

  Future<bool> restoreActivity(Activity activity) async {
    final nowUtc = truncateToUtcSeconds(DateTime.now());
    final restored = activity.copyWith(
      clearDeletedAt: true,
      version: activity.remoteId == null ? activity.version : activity.version + 1,
      syncStatus: activity.remoteId == null
          ? SyncStatus.pendingCreate
          : SyncStatus.pendingUpdate,
      updatedAt: nowUtc,
    );
    return _mutate((repo) => repo.addActivity(restored));
  }

  Future<bool> importActivities(List<Activity> activities) async {
    final nowUtc = truncateToUtcSeconds(DateTime.now());
    return _mutate((repo) async {
      for (final activity in activities) {
        final staged = activity.copyWith(
          syncStatus: activity.remoteId == null
              ? SyncStatus.pendingCreate
              : SyncStatus.pendingUpdate,
          updatedAt: nowUtc,
        );
        await repo.addActivity(staged);
      }
    });
  }

  Future<void> _syncTimerEndAlarm(
    Activity activity, {
    DateTime? now,
    bool requestPermission = false,
  }) async {
    try {
      final service = ref.read(notificationServiceProvider);
      if (activity.status == ActivityStatus.inProgress) {
        final current = now ?? DateTime.now();
        final remaining =
            ActivityTimerLogic.remaining(activity, now: current);
        if (remaining <= Duration.zero) {
          await service.cancelTimerEndNotification(activity.id);
          return;
        }
        if (requestPermission) {
          final granted = await service.requestPermissions();
          if (!granted) {
            return;
          }
        }
        await service.scheduleTimerEndNotification(
          activity: activity,
          endAt: current.add(remaining),
        );
      } else {
        await service.cancelTimerEndNotification(activity.id);
      }
    } catch (_) {
      // Operasi timer tetap berjalan meski notifikasi gagal/ditolak OS.
    }
  }

  Future<void> _syncHourlyReminders(Activity activity) async {
    try {
      final service = ref.read(notificationServiceProvider);
      if (activity.hourlyReminder &&
          activity.scheduledAt != null &&
          !activity.isDone &&
          activity.status != ActivityStatus.cancelled) {
        await service.scheduleHourlyReminders(activity: activity);
      } else {
        await service.cancelHourlyReminders(activity.id);
      }
    } catch (_) {
      // Jangan menghambat CRUD aktivitas bila notifikasi ditolak/gagal.
    }
  }

  Future<bool> updateActivity(
    Activity activity, {
    DateTime? now,
    bool requestNotificationPermission = false,
  }) async {
    final nowUtc = truncateToUtcSeconds(DateTime.now());
    final nextSyncStatus = activity.syncStatus == SyncStatus.pendingCreate
        ? SyncStatus.pendingCreate
        : SyncStatus.pendingUpdate;
    final updated = activity.copyWith(
      version: activity.version + 1,
      syncStatus: nextSyncStatus,
      updatedAt: nowUtc,
    );
    final ok = await _mutate((repo) => repo.updateActivity(updated));
    if (ok && ref.mounted) {
      await _syncTimerEndAlarm(
        updated,
        now: now,
        requestPermission: requestNotificationPermission,
      );
      await _syncHourlyReminders(updated);
    }
    return ok;
  }

  Future<bool> deleteActivity(String id) async {
    final ok = await _mutate((repo) => repo.deleteActivity(id));
    if (ok && ref.mounted) {
      try {
        final service = ref.read(notificationServiceProvider);
        await service.cancelTimerEndNotification(id);
        await service.cancelHourlyReminders(id);
        await service.cancelReminder(id);
      } catch (_) {}
    }
    return ok;
  }

  Future<bool> startActivity(Activity activity, {DateTime? now}) async {
    final updated = ActivityTimerLogic.start(activity, now: now);
    return updateActivity(
      updated,
      now: now,
      requestNotificationPermission: true,
    );
  }

  Future<bool> pauseActivity(Activity activity, {DateTime? now}) async {
    final updated = ActivityTimerLogic.pause(activity, now: now);
    return updateActivity(updated, now: now);
  }

  Future<bool> resumeActivity(Activity activity, {DateTime? now}) async {
    final updated = ActivityTimerLogic.resume(activity, now: now);
    return updateActivity(updated, now: now);
  }

  Future<bool> finishActivity(Activity activity, {DateTime? now}) async {
    final updated = ActivityTimerLogic.finish(activity, now: now);
    return updateActivity(updated, now: now);
  }

  Future<bool> cancelActivity(Activity activity, {DateTime? now}) async {
    final updated = ActivityTimerLogic.cancel(activity, now: now);
    return updateActivity(updated, now: now);
  }

  Future<bool> resetActivity(Activity activity) async {
    final updated = ActivityTimerLogic.reset(activity);
    return updateActivity(updated);
  }

  Future<bool> deferActivity(
    Activity activity, {
    Duration by = MicroMissionService.defaultDeferDuration,
    DateTime? now,
  }) async {
    final updated = MicroMissionService.defer(activity, by: by, now: now);
    return updateActivity(updated, now: now);
  }
}
