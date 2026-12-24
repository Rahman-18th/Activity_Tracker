import '../entities/activity.dart';

abstract class ActivityRepository {
  Future<List<Activity>> getActivities();
  Future<void> addActivity(Activity activity);
  Future<void> updateActivity(Activity activity);
  Future<void> deleteActivity(String id);
}
