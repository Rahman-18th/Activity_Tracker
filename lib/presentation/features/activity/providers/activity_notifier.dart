import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/datasources/local/app_database.dart';
import '../../../../data/repositories/drift_activity_repository.dart';
import '../../../../domain/entities/activity.dart';
import '../../../../domain/entities/activity_filter.dart';
import '../../../../domain/repositories/activity_repository.dart';
import '../../../../domain/services/activity_timer.dart';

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

  Future<void> _mutate(Future<void> Function(ActivityRepository repo) op) async {
    final repository = ref.read(activityRepositoryProvider);
    state = await AsyncValue.guard(() async {
      await op(repository);
      return repository.getActivities();
    });
  }

  Future<void> addActivity(String name, int durationMinutes) async {
    final nowUtc = truncateToUtcSeconds(DateTime.now());
    final newActivity = Activity(
      name: name,
      durationMinutes: durationMinutes,
      syncStatus: SyncStatus.pendingCreate,
      version: 1,
      updatedAt: nowUtc,
    );
    await _mutate((repo) => repo.addActivity(newActivity));
  }

  Future<void> restoreActivity(Activity activity) async {
    final nowUtc = truncateToUtcSeconds(DateTime.now());
    final restored = activity.copyWith(
      clearDeletedAt: true,
      version: activity.remoteId == null ? activity.version : activity.version + 1,
      syncStatus: activity.remoteId == null
          ? SyncStatus.pendingCreate
          : SyncStatus.pendingUpdate,
      updatedAt: nowUtc,
    );
    await _mutate((repo) => repo.addActivity(restored));
  }

  Future<void> importActivities(List<Activity> activities) async {
    final nowUtc = truncateToUtcSeconds(DateTime.now());
    await _mutate((repo) async {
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

  Future<void> updateActivity(Activity activity) async {
    final nowUtc = truncateToUtcSeconds(DateTime.now());
    final nextSyncStatus = activity.syncStatus == SyncStatus.pendingCreate
        ? SyncStatus.pendingCreate
        : SyncStatus.pendingUpdate;
    final updated = activity.copyWith(
      version: activity.version + 1,
      syncStatus: nextSyncStatus,
      updatedAt: nowUtc,
    );
    await _mutate((repo) => repo.updateActivity(updated));
  }

  Future<void> deleteActivity(String id) async {
    await _mutate((repo) => repo.deleteActivity(id));
  }

  Future<void> startActivity(Activity activity, {DateTime? now}) async {
    final updated = ActivityTimerLogic.start(activity, now: now);
    await updateActivity(updated);
  }

  Future<void> pauseActivity(Activity activity, {DateTime? now}) async {
    final updated = ActivityTimerLogic.pause(activity, now: now);
    await updateActivity(updated);
  }

  Future<void> resumeActivity(Activity activity, {DateTime? now}) async {
    final updated = ActivityTimerLogic.resume(activity, now: now);
    await updateActivity(updated);
  }

  Future<void> finishActivity(Activity activity, {DateTime? now}) async {
    final updated = ActivityTimerLogic.finish(activity, now: now);
    await updateActivity(updated);
  }

  Future<void> cancelActivity(Activity activity, {DateTime? now}) async {
    final updated = ActivityTimerLogic.cancel(activity, now: now);
    await updateActivity(updated);
  }

  Future<void> resetActivity(Activity activity) async {
    final updated = ActivityTimerLogic.reset(activity);
    await updateActivity(updated);
  }
}
