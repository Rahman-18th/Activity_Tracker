import '../entities/activity.dart';

abstract class ActivitySyncLocalStore {
  Future<List<Activity>> getPendingSyncActivities();
  Future<Activity?> getActivityById(String id);
  Future<void> saveSyncedActivity(Activity activity);
  Future<void> updateSyncMetadata(Activity activity);
}
