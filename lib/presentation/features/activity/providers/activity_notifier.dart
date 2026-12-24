import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../data/datasources/local/app_database.dart';
import '../../../../data/repositories/drift_activity_repository.dart';
import '../../../../domain/entities/activity.dart';
import '../../../../domain/repositories/activity_repository.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

final activityRepositoryProvider = Provider<ActivityRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return DriftActivityRepository(db);
});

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

  Future<void> addActivity(String name, int durationMinutes) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repository = ref.read(activityRepositoryProvider);
      final newActivity = Activity(
        name: name,
        durationMinutes: durationMinutes,
      );
      await repository.addActivity(newActivity);
      return repository.getActivities();
    });
  }

  Future<void> restoreActivity(Activity activity) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repository = ref.read(activityRepositoryProvider);
      await repository.addActivity(activity);
      return repository.getActivities();
    });
  }

  Future<void> updateActivity(Activity activity) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repository = ref.read(activityRepositoryProvider);
      await repository.updateActivity(activity);
      return repository.getActivities();
    });
  }

  Future<void> deleteActivity(String id) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repository = ref.read(activityRepositoryProvider);
      await repository.deleteActivity(id);
      return repository.getActivities();
    });
  }
}
